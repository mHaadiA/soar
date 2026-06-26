#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

source /home/sajjad/cybersoc-platform/wazuh-dashboard-readiness-common.sh

LOG="$OUT_DIR/wazuh-dashboard-fixed-verification-latest.log"
SUMMARY="$OUT_DIR/wazuh-dashboard-fixed-verification-latest-summary.txt"
TMP_DIR="$(mktemp -d /tmp/wazuh-dashboard-verify.XXXXXX)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

exec > >(tee "$LOG") 2>&1

echo "============================================================"
echo "Verify Wazuh Dashboard Readiness Fix"
echo "============================================================"
echo "Generated at: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

for cmd in docker curl python3 grep sed awk; do
  require_command "$cmd" >/dev/null
done

wait_for_manager_api() {
  local timeout_seconds="${1:-240}"
  local elapsed=0

  while [ "$elapsed" -lt "$timeout_seconds" ]; do
    local state health code
    state="$(docker inspect -f '{{.State.Status}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"
    health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"
    code="$(collect_http_code "https://127.0.0.1:55000/" "$TMP_DIR/manager-wait.out")"
    echo "Manager verify wait: state=$state health=${health:-none} http=$code"

    if [ "$state" = "running" ] && printf '%s' "$code" | grep -Eq '^(200|401)$'; then
      return 0
    fi

    sleep 10
    elapsed=$((elapsed + 10))
  done

  return 1
}

discover_credentials
detect_networks

echo
echo "=== 1. Container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager|postgres' || true

INDEXER_HEALTH="unknown"
MANAGER_HEALTH="unknown"
DASHBOARD_RUNNING="no"

INDEXER_STATUS="$(docker inspect -f '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$INDEXER_CONTAINER" 2>/dev/null || true)"
MANAGER_STATUS="$(docker inspect -f '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"
DASHBOARD_STATUS="$(docker inspect -f '{{.State.Status}}' "$DASHBOARD_CONTAINER" 2>/dev/null || true)"

if printf '%s' "$INDEXER_STATUS" | grep -Eq '^running healthy$'; then
  INDEXER_HEALTH="healthy"
else
  INDEXER_HEALTH="$INDEXER_STATUS"
fi

if printf '%s' "$MANAGER_STATUS" | grep -Eq '^running healthy$'; then
  MANAGER_HEALTH="healthy"
else
  MANAGER_HEALTH="$MANAGER_STATUS"
fi

if [ "$DASHBOARD_STATUS" = "running" ]; then
  DASHBOARD_RUNNING="yes"
fi

echo
echo "=== 2. Indexer auth and cluster health ==="
INDEXER_AUTH_CODE="SKIPPED"
INDEXER_CLUSTER_CODE="SKIPPED"
INDEXER_CLUSTER_STATUS="unknown"
WAZUH_TEMPLATE_CODE="SKIPPED"
WAZUH_TEMPLATE_PRESENT="unknown"
WAZUH_ALERT_INDICES_CODE="SKIPPED"
WAZUH_ALERT_INDICES_PRESENT="unknown"

if [ -n "${INDEXER_USERNAME:-}" ] && [ -n "${INDEXER_PASSWORD:-}" ]; then
  INDEXER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:9200/" "$TMP_DIR/indexer-root.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Indexer auth -> HTTP $INDEXER_AUTH_CODE"
  sed -n '1,80p' "$TMP_DIR/indexer-root.out" | mask_stream || true
  echo

  INDEXER_CLUSTER_CODE="$(collect_http_code "https://127.0.0.1:9200/_cluster/health?pretty" "$TMP_DIR/indexer-cluster.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Indexer cluster health -> HTTP $INDEXER_CLUSTER_CODE"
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

  WAZUH_TEMPLATE_CODE="$(collect_http_code "https://127.0.0.1:9200/_cat/templates/wazuh*?format=json" "$TMP_DIR/indexer-templates.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "_cat/templates/wazuh* -> HTTP $WAZUH_TEMPLATE_CODE"
  sed -n '1,80p' "$TMP_DIR/indexer-templates.out" | mask_stream || true
  echo

  WAZUH_ALERT_INDICES_CODE="$(collect_http_code "https://127.0.0.1:9200/_cat/indices/wazuh-alerts-*?format=json" "$TMP_DIR/indexer-alert-indices.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "_cat/indices/wazuh-alerts-* -> HTTP $WAZUH_ALERT_INDICES_CODE"
  sed -n '1,80p' "$TMP_DIR/indexer-alert-indices.out" | mask_stream || true
  echo

  if [ "$WAZUH_TEMPLATE_CODE" = "200" ] && grep -q '[{[]' "$TMP_DIR/indexer-templates.out" 2>/dev/null && ! grep -q '^\[\]$' "$TMP_DIR/indexer-templates.out" 2>/dev/null; then
    WAZUH_TEMPLATE_PRESENT="yes"
  else
    WAZUH_TEMPLATE_PRESENT="no"
  fi

  if [ "$WAZUH_ALERT_INDICES_CODE" = "200" ] && grep -q '"index"' "$TMP_DIR/indexer-alert-indices.out" 2>/dev/null; then
    WAZUH_ALERT_INDICES_PRESENT="yes"
  else
    WAZUH_ALERT_INDICES_PRESENT="no"
  fi
fi

echo
echo "=== 3. Wazuh Manager API reachability and auth ==="
wait_for_manager_api 240 || true
MANAGER_HEAD_CODE="$(curl -k -sS -I -o "$TMP_DIR/manager-head.out" -w "%{http_code}" https://127.0.0.1:55000/ 2>/dev/null || true)"
echo "Manager API HEAD -> HTTP $MANAGER_HEAD_CODE"
sed -n '1,40p' "$TMP_DIR/manager-head.out" | mask_stream || true
echo

MANAGER_AUTH_CODE="SKIPPED"
if [ -n "${API_USERNAME:-}" ] && [ -n "${API_PASSWORD:-}" ]; then
  MANAGER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:55000/security/user/authenticate?raw=true" "$TMP_DIR/manager-auth.out" -u "$API_USERNAME:$API_PASSWORD")"
  echo "Manager API auth -> HTTP $MANAGER_AUTH_CODE"
  sed -n '1,80p' "$TMP_DIR/manager-auth.out" | mask_stream || true
fi

echo
echo "=== 4. Dashboard config inside container ==="
docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml ---"
sed -n "1,220p" /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml 2>/dev/null || true
echo
echo "--- /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml ---"
sed -n "1,220p" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null || true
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
echo "=== 5. Dashboard reachability ==="
DASHBOARD_HTTP_CODE="$(curl -sS -o "$TMP_DIR/dashboard-http.out" -w "%{http_code}" http://127.0.0.1:5601/ 2>/dev/null || true)"
DASHBOARD_HTTPS_CODE="$(curl -k -sS -o "$TMP_DIR/dashboard-https.out" -w "%{http_code}" https://127.0.0.1:5601/ 2>/dev/null || true)"
echo "Dashboard HTTP -> $DASHBOARD_HTTP_CODE"
echo "Dashboard HTTPS -> $DASHBOARD_HTTPS_CODE"
sed -n '1,80p' "$TMP_DIR/dashboard-http.out" | mask_stream || true
echo
sed -n '1,80p' "$TMP_DIR/dashboard-https.out" | mask_stream || true

DASHBOARD_READY_STRING_PRESENT="no"
if grep -qi "server is not ready yet" "$TMP_DIR/dashboard-http.out" 2>/dev/null || grep -qi "server is not ready yet" "$TMP_DIR/dashboard-https.out" 2>/dev/null; then
  DASHBOARD_READY_STRING_PRESENT="yes"
fi

echo
echo "=== 6. Dashboard logs ==="
docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | tee "$TMP_DIR/dashboard-logs.txt" | mask_stream || true

RECURRING_ERROR_PATTERNS="no"
MANAGER_DNS_ERRORS="no"
if grep -Eiq 'security_exception|authentication failed|No living connections|ECONNREFUSED|certificate verify failed|unable to get local issuer certificate|Wazuh API authentication failed|fatal|exception' "$TMP_DIR/dashboard-logs.txt" 2>/dev/null; then
  RECURRING_ERROR_PATTERNS="yes"
fi
if grep -Eiq 'getaddrinfo EAI_AGAIN .*wazuh-manager|getaddrinfo EAI_AGAIN .*cybersoc-wazuh-manager-1' "$TMP_DIR/dashboard-logs.txt" 2>/dev/null; then
  MANAGER_DNS_ERRORS="yes"
fi

echo
echo "=== 7. External reachability and CyberSOC routing ==="
PUBLIC_BASE_URL="${PUBLIC_BASE_URL:-https://10.50.35.186:5601}"
PUBLIC_CONSOLE_URL="${PUBLIC_CONSOLE_URL:-https://10.50.35.186/wazuh-console/}"
PUBLIC_BASE_CODE="$(curl -k -sS -o "$TMP_DIR/public-base.out" -w "%{http_code}" "$PUBLIC_BASE_URL" 2>/dev/null || true)"
PUBLIC_CONSOLE_CODE="$(curl -k -sS -o "$TMP_DIR/public-console.out" -w "%{http_code}" "$PUBLIC_CONSOLE_URL" 2>/dev/null || true)"
echo "Public dashboard URL -> HTTP $PUBLIC_BASE_CODE"
echo "Public CyberSOC console URL -> HTTP $PUBLIC_CONSOLE_CODE"
sed -n '1,60p' "$TMP_DIR/public-console.out" | mask_stream || true

echo
echo "=== 8. CyberSOC integration registry ==="
POSTGRES_CONTAINER="$(first_postgres_container)"
REGISTRY_STATUS="unknown"
if [ -n "$POSTGRES_CONTAINER" ]; then
  docker exec "$POSTGRES_CONTAINER" sh -lc "psql -At -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" <<'SQL'
select integration_id || '|' || coalesce(base_url,'') || '|' || coalesce(status,'') || '|' || coalesce(health_state,'') || '|' || coalesce(warning,'')
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL" > "$TMP_DIR/registry.out" 2>/dev/null || true
  cat "$TMP_DIR/registry.out" | mask_stream || true
  if grep -q 'wazuh-dashboard|' "$TMP_DIR/registry.out" 2>/dev/null; then
    REGISTRY_STATUS="present"
  fi
else
  echo "Postgres container not found."
fi

echo
echo "=== 9. Frontend bundle secret scan ==="
SECRET_SCAN_HITS="$(rg -n "SecretPassword|MyS3cr37P450r|kibanaserver|wazuh-wui|INDEXER_PASSWORD|API_PASSWORD|DASHBOARD_PASSWORD" dist public 2>/dev/null || true)"
if [ -n "$SECRET_SCAN_HITS" ]; then
  printf '%s\n' "$SECRET_SCAN_HITS"
else
  echo "No Wazuh secret markers found in dist/ or public/."
fi

RESULT="pass"

if [ "$INDEXER_HEALTH" != "healthy" ]; then
  RESULT="fail"
fi
if [ "$MANAGER_HEALTH" != "healthy" ]; then
  RESULT="fail"
fi
if [ "$DASHBOARD_RUNNING" != "yes" ]; then
  RESULT="fail"
fi
if [ "$INDEXER_AUTH_CODE" != "200" ]; then
  RESULT="fail"
fi
if ! printf '%s' "$INDEXER_CLUSTER_STATUS" | grep -Eq '^(green|yellow)$'; then
  RESULT="fail"
fi
if ! printf '%s' "$MANAGER_HEAD_CODE" | grep -Eq '^(200|401)$'; then
  RESULT="fail"
fi
if [ "$MANAGER_AUTH_CODE" != "200" ]; then
  RESULT="fail"
fi
if [ "$MANAGER_DNS_ERRORS" != "no" ]; then
  RESULT="fail"
fi
if [ "$DASHBOARD_HAS_OPENSEARCH_HOSTS" != "yes" ] || [ "$DASHBOARD_HAS_WAZUH_HOSTS" != "yes" ]; then
  RESULT="fail"
fi
if [ "$DASHBOARD_READY_STRING_PRESENT" != "no" ]; then
  RESULT="fail"
fi
if [ "$WAZUH_TEMPLATE_PRESENT" != "yes" ]; then
  RESULT="fail"
fi
if [ "$RECURRING_ERROR_PATTERNS" != "no" ]; then
  RESULT="fail"
fi
if ! printf '%s' "$DASHBOARD_HTTP_CODE" | grep -Eq '^(200|302|401)$'; then
  if ! printf '%s' "$DASHBOARD_HTTPS_CODE" | grep -Eq '^(200|302|401)$'; then
    RESULT="fail"
  fi
fi
if [ "$REGISTRY_STATUS" != "present" ]; then
  RESULT="fail"
fi
if [ -n "$SECRET_SCAN_HITS" ]; then
  RESULT="fail"
fi

write_summary_lines "$SUMMARY" \
  "GENERATED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")" \
  "RESULT=$RESULT" \
  "INDEXER_HEALTH=$INDEXER_HEALTH" \
  "MANAGER_HEALTH=$MANAGER_HEALTH" \
  "DASHBOARD_RUNNING=$DASHBOARD_RUNNING" \
  "INDEXER_AUTH_CODE=$INDEXER_AUTH_CODE" \
  "INDEXER_CLUSTER_CODE=$INDEXER_CLUSTER_CODE" \
  "INDEXER_CLUSTER_STATUS=$INDEXER_CLUSTER_STATUS" \
  "WAZUH_TEMPLATE_CODE=$WAZUH_TEMPLATE_CODE" \
  "WAZUH_TEMPLATE_PRESENT=$WAZUH_TEMPLATE_PRESENT" \
  "WAZUH_ALERT_INDICES_CODE=$WAZUH_ALERT_INDICES_CODE" \
  "WAZUH_ALERT_INDICES_PRESENT=$WAZUH_ALERT_INDICES_PRESENT" \
  "MANAGER_HEAD_CODE=$MANAGER_HEAD_CODE" \
  "MANAGER_AUTH_CODE=$MANAGER_AUTH_CODE" \
  "MANAGER_DNS_ERRORS=$MANAGER_DNS_ERRORS" \
  "DASHBOARD_HTTP_CODE=$DASHBOARD_HTTP_CODE" \
  "DASHBOARD_HTTPS_CODE=$DASHBOARD_HTTPS_CODE" \
  "DASHBOARD_READY_STRING_PRESENT=$DASHBOARD_READY_STRING_PRESENT" \
  "RECURRING_ERROR_PATTERNS=$RECURRING_ERROR_PATTERNS" \
  "DASHBOARD_HAS_OPENSEARCH_HOSTS=$DASHBOARD_HAS_OPENSEARCH_HOSTS" \
  "DASHBOARD_HAS_WAZUH_HOSTS=$DASHBOARD_HAS_WAZUH_HOSTS" \
  "PUBLIC_BASE_CODE=$PUBLIC_BASE_CODE" \
  "PUBLIC_CONSOLE_CODE=$PUBLIC_CONSOLE_CODE" \
  "REGISTRY_STATUS=$REGISTRY_STATUS" \
  "INDEXER_USERNAME_SOURCE=${INDEXER_USERNAME_SOURCE:-unknown}" \
  "INDEXER_PASSWORD_SOURCE=${INDEXER_PASSWORD_SOURCE:-unknown}" \
  "INDEXER_PASSWORD_MASKED=$(mask_value "${INDEXER_PASSWORD:-}")" \
  "API_USERNAME_SOURCE=${API_USERNAME_SOURCE:-unknown}" \
  "API_PASSWORD_SOURCE=${API_PASSWORD_SOURCE:-unknown}" \
  "API_PASSWORD_MASKED=$(mask_value "${API_PASSWORD:-}")" \
  "LOG_FILE=$LOG"

{
  echo
  echo "Human summary:"
  echo "- Result: $RESULT"
  echo "- Indexer health: $INDEXER_HEALTH"
  echo "- Manager health: $MANAGER_HEALTH"
  echo "- Dashboard running: $DASHBOARD_RUNNING"
  echo "- Indexer auth: $INDEXER_AUTH_CODE"
  echo "- Indexer cluster status: $INDEXER_CLUSTER_STATUS"
  echo "- Wazuh template present: $WAZUH_TEMPLATE_PRESENT"
  echo "- Wazuh alert indices present: $WAZUH_ALERT_INDICES_PRESENT"
  echo "- Manager auth: $MANAGER_AUTH_CODE"
  echo "- Dashboard manager DNS/API errors present: $MANAGER_DNS_ERRORS"
  echo "- Dashboard localhost HTTP/HTTPS: $DASHBOARD_HTTP_CODE / $DASHBOARD_HTTPS_CODE"
  echo "- Ready string present: $DASHBOARD_READY_STRING_PRESENT"
  echo "- Dashboard log fatal/auth/cert errors present: $RECURRING_ERROR_PATTERNS"
  echo "- Public dashboard URL HTTP code: $PUBLIC_BASE_CODE"
  echo "- Public CyberSOC console URL HTTP code: $PUBLIC_CONSOLE_CODE"
  echo "- Registry row present: $REGISTRY_STATUS"
} >> "$SUMMARY"

echo
echo "============================================================"
echo "Verification complete."
echo "Log saved to: $LOG"
echo "Summary saved to: $SUMMARY"
echo "============================================================"
