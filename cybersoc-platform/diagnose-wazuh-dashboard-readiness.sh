#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

source /home/sajjad/cybersoc-platform/wazuh-dashboard-readiness-common.sh

LOG="$OUT_DIR/wazuh-dashboard-readiness-diagnosis-latest.log"
SUMMARY="$OUT_DIR/wazuh-dashboard-readiness-summary-latest.txt"
TMP_DIR="$(mktemp -d /tmp/wazuh-dashboard-readiness.XXXXXX)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

exec > >(tee "$LOG") 2>&1

echo "============================================================"
echo "Diagnose Wazuh Dashboard Readiness"
echo "============================================================"
echo "Generated at: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

MISSING_DEPS=()
for cmd in docker curl python3 grep sed awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    MISSING_DEPS+=("$cmd")
  fi
done

if [ "${#MISSING_DEPS[@]}" -gt 0 ]; then
  echo
  echo "ERROR: missing commands: $(join_csv "${MISSING_DEPS[@]}")"
  write_summary_lines "$SUMMARY" \
    "GENERATED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")" \
    "ROOT_CAUSES=UNKNOWN_NEEDS_LOG_REVIEW" \
    "STATUS=FAILED_MISSING_DEPENDENCIES" \
    "DETAIL=Missing commands: $(join_csv "${MISSING_DEPS[@]}")" \
    "LOG_FILE=$LOG"
  exit 1
fi

discover_credentials

echo
echo "=== 0. Discovered credential sources (masked) ==="
print_credential_summary

echo
echo "=== 1. Container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager|postgres' || true

echo
echo "=== 2. Container inspect (masked) ==="
for container in "$INDEXER_CONTAINER" "$MANAGER_CONTAINER" "$DASHBOARD_CONTAINER"; do
  echo
  echo "--- docker inspect $container ---"
  docker inspect "$container" 2>&1 | mask_stream || true
done

echo
echo "=== 3. Dashboard logs ==="
docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | tee "$TMP_DIR/dashboard.logs" | mask_stream || true

echo
echo "=== 4. Indexer logs ==="
docker logs --tail 300 "$INDEXER_CONTAINER" 2>&1 | tee "$TMP_DIR/indexer.logs" | mask_stream || true

echo
echo "=== 5. Manager logs ==="
docker logs --tail 300 "$MANAGER_CONTAINER" 2>&1 | tee "$TMP_DIR/manager.logs" | mask_stream || true

echo
echo "=== 6. Dashboard config inside container ==="
docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml ---"
sed -n "1,220p" /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml 2>/dev/null || true
echo
echo "--- /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml ---"
sed -n "1,220p" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null || true
echo
echo "--- discovered config files ---"
find /usr/share/wazuh-dashboard -maxdepth 5 -type f \( -name "*wazuh*.yml" -o -name "*dashboards*.yml" \) -print 2>/dev/null || true
' 2>&1 | tee "$TMP_DIR/dashboard-config.txt" | mask_stream || true

DASHBOARD_HAS_OPENSEARCH_HOSTS="no"
DASHBOARD_HAS_WAZUH_HOSTS="no"
if grep -Eq 'opensearch\.hosts' "$TMP_DIR/dashboard-config.txt" 2>/dev/null; then
  DASHBOARD_HAS_OPENSEARCH_HOSTS="yes"
fi
if grep -Eq '^[[:space:]]*hosts:[[:space:]]*$' "$TMP_DIR/dashboard-config.txt" 2>/dev/null; then
  DASHBOARD_HAS_WAZUH_HOSTS="yes"
fi

echo
echo "=== 7. Host checks ==="
INDEXER_HEAD_CODE="$(curl -k -sS -I -o "$TMP_DIR/indexer-head.txt" -w "%{http_code}" https://127.0.0.1:9200/ 2>/dev/null || true)"
echo "curl -k -I https://127.0.0.1:9200/ -> HTTP $INDEXER_HEAD_CODE"
sed -n '1,40p' "$TMP_DIR/indexer-head.txt" | mask_stream || true
echo

MANAGER_HEAD_CODE="$(curl -k -sS -I -o "$TMP_DIR/manager-head.txt" -w "%{http_code}" https://127.0.0.1:55000/ 2>/dev/null || true)"
echo "curl -k -I https://127.0.0.1:55000/ -> HTTP $MANAGER_HEAD_CODE"
sed -n '1,40p' "$TMP_DIR/manager-head.txt" | mask_stream || true
echo

DASHBOARD_HTTP_CODE="$(curl -sS -I -o "$TMP_DIR/dashboard-head.txt" -w "%{http_code}" http://127.0.0.1:5601/ 2>/dev/null || true)"
echo "curl -I http://127.0.0.1:5601/ -> HTTP $DASHBOARD_HTTP_CODE"
sed -n '1,40p' "$TMP_DIR/dashboard-head.txt" | mask_stream || true

echo
echo "=== 8. Authenticated indexer checks ==="
INDEXER_AUTH_CODE="SKIPPED"
INDEXER_CLUSTER_CODE="SKIPPED"
INDEXER_CLUSTER_STATUS="unknown"
if [ -n "${INDEXER_USERNAME:-}" ] && [ -n "${INDEXER_PASSWORD:-}" ]; then
  INDEXER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:9200/" "$TMP_DIR/indexer-auth-root.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Authenticated root request -> HTTP $INDEXER_AUTH_CODE"
  sed -n '1,80p' "$TMP_DIR/indexer-auth-root.out" | mask_stream || true
  echo

  INDEXER_CLUSTER_CODE="$(collect_http_code "https://127.0.0.1:9200/_cluster/health?pretty" "$TMP_DIR/indexer-cluster.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Authenticated cluster health -> HTTP $INDEXER_CLUSTER_CODE"
  sed -n '1,120p' "$TMP_DIR/indexer-cluster.out" | mask_stream || true
  echo

  INDEXER_CLUSTER_STATUS="$(
    python3 - "$TMP_DIR/indexer-cluster.out" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
try:
    data = json.loads(path.read_text())
    print(data.get("status", "unknown"))
except Exception:
    print("unknown")
PY
  )"

  INDEXER_CAT_CODE="$(collect_http_code "https://127.0.0.1:9200/_cat/indices?v" "$TMP_DIR/indexer-cat.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Authenticated cat indices -> HTTP $INDEXER_CAT_CODE"
  sed -n '1,120p' "$TMP_DIR/indexer-cat.out" | mask_stream || true
else
  echo "Indexer credentials could not be discovered from local files or environment."
fi

INDEXER_SECURITY_UNINITIALIZED="no"
if contains_text "$TMP_DIR/indexer-auth-root.out" 'OpenSearch Security not initialized'; then
  INDEXER_SECURITY_UNINITIALIZED="yes"
fi

echo
echo "=== 9. Wazuh Manager API auth check ==="
MANAGER_AUTH_CODE="SKIPPED"
if [ -n "${API_USERNAME:-}" ] && [ -n "${API_PASSWORD:-}" ]; then
  MANAGER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:55000/security/user/authenticate?raw=true" "$TMP_DIR/manager-auth.out" -u "$API_USERNAME:$API_PASSWORD")"
  echo "Authenticated manager API request -> HTTP $MANAGER_AUTH_CODE"
  sed -n '1,120p' "$TMP_DIR/manager-auth.out" | mask_stream || true
else
  echo "Wazuh API credentials could not be discovered from local files or environment."
fi

echo
echo "=== 10. Docker network DNS and HTTP probes ==="
detect_networks
echo "Indexer networks:"
printf '%s\n' "${INDEXER_NETWORKS:-"(none)"}"
echo "Manager networks:"
printf '%s\n' "${MANAGER_NETWORKS:-"(none)"}"
echo "Dashboard networks:"
printf '%s\n' "${DASHBOARD_NETWORKS:-"(none)"}"

NETWORK_PROBE_IMAGE="${NETWORK_PROBE_IMAGE:-curlimages/curl:8.10.1}"
probe_network() {
  local network_name="$1"
  local outfile="$2"
  docker run --rm --network "$network_name" "$NETWORK_PROBE_IMAGE" sh -lc "
    echo '--- network: $network_name ---'
    for target in '$INDEXER_CONTAINER:9200 https' 'wazuh-indexer:9200 https' '$MANAGER_CONTAINER:55000 https' 'wazuh-manager:55000 https' '$DASHBOARD_CONTAINER:5601 http'; do
      name=\${target%%:*}
      rest=\${target#*:}
      port=\${rest%% *}
      scheme=\${rest#* }
      if command -v getent >/dev/null 2>&1; then
        echo \"getent hosts \$name:\"
        getent hosts \"\$name\" || true
      fi
      code=\$(curl -k -sS -o /tmp/probe.out -w '%{http_code}' --connect-timeout 5 \"\$scheme://\$name:\$port/\" 2>/dev/null || true)
      echo \"curl \$scheme://\$name:\$port/ -> HTTP \$code\"
      head -c 200 /tmp/probe.out 2>/dev/null || true
      echo
    done
  " 2>&1 | tee "$outfile" | mask_stream || true
}

if [ -n "${INDEXER_PRIMARY_NETWORK:-}" ]; then
  probe_network "$INDEXER_PRIMARY_NETWORK" "$TMP_DIR/network-indexer.txt"
fi
if [ -n "${MANAGER_PRIMARY_NETWORK:-}" ] && [ "$MANAGER_PRIMARY_NETWORK" != "${INDEXER_PRIMARY_NETWORK:-}" ]; then
  probe_network "$MANAGER_PRIMARY_NETWORK" "$TMP_DIR/network-manager.txt"
fi

echo
echo "=== 11. Resource checks ==="
VM_MAX_MAP_COUNT="$(sysctl -n vm.max_map_count 2>/dev/null || echo unavailable)"
echo "sysctl vm.max_map_count -> $VM_MAX_MAP_COUNT"
free -h || true
df -h || true
docker stats --no-stream || true

echo
echo "=== 12. Search config/secrets safely ==="
grep -Rni "INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD|DASHBOARD_USERNAME|DASHBOARD_PASSWORD|API_USERNAME|API_PASSWORD|wazuh-wui|kibanaserver|SecretPassword" \
  docker-compose*.yml .env* wazuh* backend/.env 2>/dev/null | mask_stream || true

echo
echo "=== 13. Certificate checks ==="
docker inspect "$INDEXER_CONTAINER" 2>&1 | mask_stream || true
docker exec "$INDEXER_CONTAINER" sh -lc '
ls -lah /usr/share/wazuh-indexer/certs /usr/share/wazuh-indexer/config 2>/dev/null || true
echo
grep -Rni "plugins.security\|ssl\|pem\|cert" /usr/share/wazuh-indexer/config 2>/dev/null || true
' 2>&1 | tee "$TMP_DIR/indexer-certs.txt" | mask_stream || true

CAUSES=()

if [ "$INDEXER_HEAD_CODE" = "000" ]; then
  CAUSES+=("INDEXER_UNREACHABLE")
fi

if [ "$INDEXER_AUTH_CODE" = "401" ] || [ "$INDEXER_AUTH_CODE" = "403" ]; then
  CAUSES+=("INDEXER_AUTH_FAILED")
fi

if [ "$INDEXER_SECURITY_UNINITIALIZED" = "yes" ] || [ "$INDEXER_CLUSTER_STATUS" = "red" ] || contains_text "$TMP_DIR/indexer.logs" 'OpenSearch Security not initialized'; then
  CAUSES+=("INDEXER_CLUSTER_UNHEALTHY")
fi

if [ "$DASHBOARD_HAS_OPENSEARCH_HOSTS" != "yes" ] || [ "$DASHBOARD_HAS_WAZUH_HOSTS" != "yes" ]; then
  CAUSES+=("DASHBOARD_CONFIG_BAD")
fi

if [ "$MANAGER_HEAD_CODE" = "000" ]; then
  CAUSES+=("WAZUH_API_UNREACHABLE")
fi

if [ "$MANAGER_AUTH_CODE" = "401" ] || [ "$MANAGER_AUTH_CODE" = "403" ]; then
  CAUSES+=("WAZUH_API_AUTH_FAILED")
fi

if contains_text "$TMP_DIR/dashboard.logs" 'certificate verify failed|unable to get local issuer certificate|hostname verification failed'; then
  CAUSES+=("CERTIFICATE_HOSTNAME_MISMATCH")
fi

if grep -Eq 'No such file|cannot access' "$TMP_DIR/indexer-certs.txt" 2>/dev/null; then
  CAUSES+=("CERTIFICATE_MOUNT_MISSING")
fi

if [ -n "${INDEXER_PRIMARY_NETWORK:-}" ] && [ -n "${MANAGER_PRIMARY_NETWORK:-}" ] && [ "$INDEXER_PRIMARY_NETWORK" != "$MANAGER_PRIMARY_NETWORK" ]; then
  CAUSES+=("DOCKER_NETWORK_DNS_ISSUE")
fi

if [ "$VM_MAX_MAP_COUNT" != "unavailable" ] && [ "$VM_MAX_MAP_COUNT" -lt 262144 ] 2>/dev/null; then
  CAUSES+=("RESOURCE_LIMIT")
fi

VERSION_MISMATCH="no"
if docker ps -a --format '{{.Names}} {{.Image}}' | grep -E 'wazuh-(indexer|manager|dashboard):4\.7\.0' >/dev/null 2>&1; then
  VERSION_MISMATCH="no"
else
  VERSION_MISMATCH="yes"
  CAUSES+=("VERSION_MISMATCH")
fi

if [ "${#CAUSES[@]}" -eq 0 ]; then
  CAUSES+=("UNKNOWN_NEEDS_LOG_REVIEW")
fi

UNIQUE_CAUSES="$(
  printf '%s\n' "${CAUSES[@]}" | awk '!seen[$0]++'
)"

SUMMARY_LINES=(
  "GENERATED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  "ROOT_CAUSES=$(printf '%s' "$UNIQUE_CAUSES" | paste -sd, -)"
  "INDEXER_HEAD_CODE=$INDEXER_HEAD_CODE"
  "INDEXER_AUTH_CODE=$INDEXER_AUTH_CODE"
  "INDEXER_CLUSTER_CODE=$INDEXER_CLUSTER_CODE"
  "INDEXER_CLUSTER_STATUS=$INDEXER_CLUSTER_STATUS"
  "INDEXER_SECURITY_UNINITIALIZED=$INDEXER_SECURITY_UNINITIALIZED"
  "MANAGER_HEAD_CODE=$MANAGER_HEAD_CODE"
  "MANAGER_AUTH_CODE=$MANAGER_AUTH_CODE"
  "DASHBOARD_HTTP_CODE=$DASHBOARD_HTTP_CODE"
  "DASHBOARD_HAS_OPENSEARCH_HOSTS=$DASHBOARD_HAS_OPENSEARCH_HOSTS"
  "DASHBOARD_HAS_WAZUH_HOSTS=$DASHBOARD_HAS_WAZUH_HOSTS"
  "INDEXER_PRIMARY_NETWORK=${INDEXER_PRIMARY_NETWORK:-}"
  "MANAGER_PRIMARY_NETWORK=${MANAGER_PRIMARY_NETWORK:-}"
  "DASHBOARD_NETWORKS=$(printf '%s' "${DASHBOARD_NETWORKS:-}" | tr '\n' ',' | sed 's/,$//')"
  "VM_MAX_MAP_COUNT=$VM_MAX_MAP_COUNT"
  "INDEXER_USERNAME_SOURCE=${INDEXER_USERNAME_SOURCE:-unknown}"
  "INDEXER_USERNAME=${INDEXER_USERNAME:-}"
  "INDEXER_PASSWORD_SOURCE=${INDEXER_PASSWORD_SOURCE:-unknown}"
  "INDEXER_PASSWORD_MASKED=$(mask_value "${INDEXER_PASSWORD:-}")"
  "API_USERNAME_SOURCE=${API_USERNAME_SOURCE:-unknown}"
  "API_USERNAME=${API_USERNAME:-}"
  "API_PASSWORD_SOURCE=${API_PASSWORD_SOURCE:-unknown}"
  "API_PASSWORD_MASKED=$(mask_value "${API_PASSWORD:-}")"
  "LOG_FILE=$LOG"
)

write_summary_lines "$SUMMARY" "${SUMMARY_LINES[@]}"
{
  echo
  echo "Human summary:"
  echo "- Root causes: $(printf '%s' "$UNIQUE_CAUSES" | paste -sd, -)"
  echo "- Indexer root HEAD: $INDEXER_HEAD_CODE"
  echo "- Indexer auth: $INDEXER_AUTH_CODE"
  echo "- Indexer cluster status: $INDEXER_CLUSTER_STATUS"
  echo "- Manager HEAD: $MANAGER_HEAD_CODE"
  echo "- Manager auth: $MANAGER_AUTH_CODE"
  echo "- Dashboard localhost: $DASHBOARD_HTTP_CODE"
  echo "- Dashboard opensearch.hosts present: $DASHBOARD_HAS_OPENSEARCH_HOSTS"
  echo "- Dashboard wazuh hosts block present: $DASHBOARD_HAS_WAZUH_HOSTS"
  echo "- Indexer network: ${INDEXER_PRIMARY_NETWORK:-unknown}"
  echo "- Manager network: ${MANAGER_PRIMARY_NETWORK:-unknown}"
  echo "- Dashboard networks: $(printf '%s' "${DASHBOARD_NETWORKS:-unknown}" | tr '\n' ',' | sed 's/,$//')"
} >> "$SUMMARY"

echo
echo "============================================================"
echo "Diagnosis complete."
echo "Log saved to: $LOG"
echo "Summary saved to: $SUMMARY"
echo "============================================================"
