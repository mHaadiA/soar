#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

source /home/sajjad/cybersoc-platform/wazuh-dashboard-readiness-common.sh

DIAG_SCRIPT="$REPO_ROOT/diagnose-wazuh-dashboard-readiness.sh"
DIAG_SUMMARY="$OUT_DIR/wazuh-dashboard-readiness-summary-latest.txt"
LOG="$OUT_DIR/wazuh-dashboard-readiness-repair-latest.log"
SUMMARY="$OUT_DIR/wazuh-dashboard-readiness-repair-summary-latest.txt"
TS="$(date -u +"%Y-%m-%dT%H%M%SZ")"
BACKUP_DIR="$REPO_ROOT/backups/wazuh-dashboard-readiness-repair-$TS"
TMP_DIR="$(mktemp -d /tmp/wazuh-dashboard-repair.XXXXXX)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

mkdir -p "$BACKUP_DIR"

exec > >(tee "$LOG") 2>&1

wait_for_container_running() {
  local container="$1"
  local timeout_seconds="${2:-180}"
  local elapsed=0

  while [ "$elapsed" -lt "$timeout_seconds" ]; do
    if [ "$(docker inspect -f '{{.State.Status}}' "$container" 2>/dev/null || true)" = "running" ]; then
      return 0
    fi
    sleep 5
    elapsed=$((elapsed + 5))
  done

  return 1
}

wait_for_manager_api() {
  local timeout_seconds="${1:-420}"
  local elapsed=0

  while [ "$elapsed" -lt "$timeout_seconds" ]; do
    local state health code
    state="$(docker inspect -f '{{.State.Status}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"
    health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"
    code="$(collect_http_code "https://127.0.0.1:55000/" "$TMP_DIR/manager-wait.out")"
    echo "Manager wait: state=$state health=${health:-none} http=$code"

    if [ "$state" = "running" ] && printf '%s' "$code" | grep -Eq '^(200|401)$'; then
      return 0
    fi

    sleep 10
    elapsed=$((elapsed + 10))
  done

  return 1
}

echo "============================================================"
echo "Repair Wazuh Dashboard Readiness"
echo "============================================================"
echo "Generated at: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

for cmd in docker curl python3 grep sed awk; do
  require_command "$cmd" >/dev/null
done

if [ ! -x "$DIAG_SCRIPT" ]; then
  chmod +x "$DIAG_SCRIPT"
fi

if [ ! -f "$DIAG_SUMMARY" ]; then
  echo
  echo "No diagnosis summary found. Running diagnosis first."
  "$DIAG_SCRIPT"
fi

discover_credentials
detect_networks

ROOT_CAUSES="$(grep '^ROOT_CAUSES=' "$DIAG_SUMMARY" | head -n 1 | cut -d= -f2- || true)"
INDEXER_SECURITY_UNINITIALIZED="$(grep '^INDEXER_SECURITY_UNINITIALIZED=' "$DIAG_SUMMARY" | head -n 1 | cut -d= -f2- || true)"
INDEXER_CLUSTER_STATUS="$(grep '^INDEXER_CLUSTER_STATUS=' "$DIAG_SUMMARY" | head -n 1 | cut -d= -f2- || true)"

echo
echo "=== 0. Using diagnosis summary ==="
echo "Root causes: ${ROOT_CAUSES:-unknown}"
echo "Indexer security uninitialized: ${INDEXER_SECURITY_UNINITIALIZED:-unknown}"
echo "Indexer cluster status: ${INDEXER_CLUSTER_STATUS:-unknown}"
echo
print_credential_summary

echo
echo "=== 1. Preflight checks ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager|postgres' || true

INDEXER_STATE="$(docker inspect -f '{{.State.Status}}' "$INDEXER_CONTAINER" 2>/dev/null || true)"
MANAGER_STATE="$(docker inspect -f '{{.State.Status}}' "$MANAGER_CONTAINER" 2>/dev/null || true)"

if ! docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER"; then
  if [ "$INDEXER_STATE" = "exited" ] || [ "$INDEXER_STATE" = "created" ]; then
    echo "Indexer container exists but is not running. Attempting safe start: $INDEXER_CONTAINER"
    docker start "$INDEXER_CONTAINER" 2>&1 | mask_stream || true
    sleep 10
  fi
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER"; then
  echo "ERROR: indexer container is not running: $INDEXER_CONTAINER"
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  if [ "$MANAGER_STATE" = "exited" ] || [ "$MANAGER_STATE" = "created" ]; then
    echo "Manager container exists but is not running. Attempting safe start: $MANAGER_CONTAINER"
    docker start "$MANAGER_CONTAINER" 2>&1 | mask_stream || true
    wait_for_container_running "$MANAGER_CONTAINER" 180 || true
  fi
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "Waiting for Wazuh manager API readiness before touching dashboard..."
if ! wait_for_manager_api 420; then
  echo "ERROR: Wazuh manager container is running but API on 55000 never became reachable."
  echo "Repair stopped before recreating the dashboard."
  exit 1
fi

if [ -z "${INDEXER_PRIMARY_NETWORK:-}" ] || [ -z "${MANAGER_PRIMARY_NETWORK:-}" ]; then
  echo "ERROR: could not determine indexer and manager Docker networks."
  exit 1
fi

echo "Indexer primary network: $INDEXER_PRIMARY_NETWORK"
echo "Manager primary network: $MANAGER_PRIMARY_NETWORK"

echo
echo "=== 2. Safe indexer security bootstrap, only if required ==="
if printf '%s' "${ROOT_CAUSES:-}" | grep -q 'INDEXER_CLUSTER_UNHEALTHY' && [ "${INDEXER_SECURITY_UNINITIALIZED:-no}" = "yes" ]; then
  echo "Attempting in-place indexer security initialization. No indexer data volumes will be deleted."
  docker exec -u 0 "$INDEXER_CONTAINER" sh -lc '
set -e
INIT_TOOL="$(find /usr/share/wazuh-indexer -type f -name indexer-security-init.sh 2>/dev/null | head -n 1)"
SECURITY_TOOL="$(find /usr/share/wazuh-indexer -type f -name securityadmin.sh 2>/dev/null | head -n 1)"
CONFIG_DIR="$(find /usr/share/wazuh-indexer -type f -name internal_users.yml 2>/dev/null | head -n 1 | xargs -r dirname)"

if [ -z "$CONFIG_DIR" ] && [ -d /usr/share/wazuh-indexer/plugins/opensearch-security/securityconfig ]; then
  CONFIG_DIR=/usr/share/wazuh-indexer/plugins/opensearch-security/securityconfig
fi

if [ -d /usr/share/wazuh-indexer/jdk ]; then
  export OPENSEARCH_JAVA_HOME=/usr/share/wazuh-indexer/jdk
  export JAVA_HOME=/usr/share/wazuh-indexer/jdk
  export PATH="$JAVA_HOME/bin:$PATH"
elif command -v java >/dev/null 2>&1; then
  JAVA_BIN="$(readlink -f "$(command -v java)")"
  JAVA_HOME_CANDIDATE="$(dirname "$(dirname "$JAVA_BIN")")"
  export JAVA_HOME="$JAVA_HOME_CANDIDATE"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

echo "JAVA_HOME=${JAVA_HOME:-unset}"
echo "OPENSEARCH_JAVA_HOME=${OPENSEARCH_JAVA_HOME:-unset}"
echo "CONFIG_DIR=${CONFIG_DIR:-unset}"

if [ -n "$INIT_TOOL" ]; then
  echo "Using: $INIT_TOOL"
  sh "$INIT_TOOL"
elif [ -n "$SECURITY_TOOL" ] && [ -n "$CONFIG_DIR" ]; then
  echo "Using: $SECURITY_TOOL"
  chmod +x "$SECURITY_TOOL" || true
  bash "$SECURITY_TOOL" \
    -cd "$CONFIG_DIR" \
    -icl \
    -nhnv \
    -h 127.0.0.1 \
    -p 9200 \
    -cacert /usr/share/wazuh-indexer/certs/root-ca.pem \
    -cert /usr/share/wazuh-indexer/certs/admin.pem \
    -key /usr/share/wazuh-indexer/certs/admin-key.pem
else
  echo "ERROR: no indexer security initialization tool found inside $HOSTNAME"
  exit 2
fi
' 2>&1 | mask_stream
else
  echo "Diagnosis did not indicate indexer security initialization is required."
fi

echo
echo "=== 3. Verify indexer and manager auth before touching dashboard ==="
INDEXER_AUTH_CODE="SKIPPED"
MANAGER_AUTH_CODE="SKIPPED"
WAZUH_TEMPLATE_PRESENT="unknown"
WAZUH_ALERT_INDICES_PRESENT="unknown"

if [ -n "${INDEXER_USERNAME:-}" ] && [ -n "${INDEXER_PASSWORD:-}" ]; then
  INDEXER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:9200/" "$TMP_DIR/indexer-root.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
  echo "Indexer auth -> HTTP $INDEXER_AUTH_CODE"
  sed -n '1,80p' "$TMP_DIR/indexer-root.out" | mask_stream || true
fi

if contains_text "$TMP_DIR/indexer-root.out" 'OpenSearch Security not initialized'; then
  echo
  echo "ERROR: indexer still reports 'OpenSearch Security not initialized'. Recreating the dashboard would not fix readiness."
  exit 1
fi

if [ "$INDEXER_AUTH_CODE" != "200" ]; then
  echo
  echo "ERROR: verified indexer auth did not return HTTP 200. Refusing to recreate the dashboard against an unverified indexer."
  exit 1
fi

if [ -n "${API_USERNAME:-}" ] && [ -n "${API_PASSWORD:-}" ]; then
  MANAGER_AUTH_CODE="$(collect_http_code "https://127.0.0.1:55000/security/user/authenticate?raw=true" "$TMP_DIR/manager-auth.out" -u "$API_USERNAME:$API_PASSWORD")"
  echo "Wazuh API auth -> HTTP $MANAGER_AUTH_CODE"
  sed -n '1,80p' "$TMP_DIR/manager-auth.out" | mask_stream || true
fi

if [ "$MANAGER_AUTH_CODE" != "200" ]; then
  echo
  echo "ERROR: verified Wazuh API auth did not return HTTP 200. Refusing to recreate the dashboard with unverified API credentials."
  exit 1
fi

echo
echo "=== 3b. Check Wazuh template and alert index presence ==="
TEMPLATE_CODE="$(collect_http_code "https://127.0.0.1:9200/_cat/templates/wazuh*?format=json" "$TMP_DIR/indexer-templates.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"
ALERT_INDICES_CODE="$(collect_http_code "https://127.0.0.1:9200/_cat/indices/wazuh-alerts-*?format=json" "$TMP_DIR/indexer-alert-indices.out" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD")"

echo "_cat/templates/wazuh* -> HTTP $TEMPLATE_CODE"
sed -n '1,80p' "$TMP_DIR/indexer-templates.out" | mask_stream || true
echo
echo "_cat/indices/wazuh-alerts-* -> HTTP $ALERT_INDICES_CODE"
sed -n '1,80p' "$TMP_DIR/indexer-alert-indices.out" | mask_stream || true

if [ "$TEMPLATE_CODE" = "200" ] && grep -q '[{[]' "$TMP_DIR/indexer-templates.out" 2>/dev/null && ! grep -q '^\[\]$' "$TMP_DIR/indexer-templates.out" 2>/dev/null; then
  WAZUH_TEMPLATE_PRESENT="yes"
else
  WAZUH_TEMPLATE_PRESENT="no"
fi

if [ "$ALERT_INDICES_CODE" = "200" ] && grep -q '"index"' "$TMP_DIR/indexer-alert-indices.out" 2>/dev/null; then
  WAZUH_ALERT_INDICES_PRESENT="yes"
else
  WAZUH_ALERT_INDICES_PRESENT="no"
fi

if [ "$WAZUH_TEMPLATE_PRESENT" != "yes" ]; then
  echo
  echo "WARNING: No Wazuh template was found in the Indexer for wazuh-alerts-*."
  echo "The dashboard API can still be repaired, but the Alerts view may continue showing:"
  echo "\"No template found for the selected index-pattern title [wazuh-alerts-*]\""
fi

echo
echo "=== 4. Backup current dashboard config ==="
BKP_OPENSEARCH_CONFIG=""
BKP_WAZUH_CONFIG=""
BKP_WAZUH_DASHBOARD_BASE=""
BKP_PUBLIC_REDIRECT=""
for path in \
  "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml" \
  "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml" \
  "$REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml" \
  "$REPO_ROOT/public/wazuh-console/index.html"; do
  if [ -f "$path" ]; then
    backup_name="$(printf '%s' "${path#$REPO_ROOT/}" | tr '/' '_').bak"
    cp "$path" "$BACKUP_DIR/$backup_name"
    echo "Backed up: $path"
    case "$path" in
      "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml") BKP_OPENSEARCH_CONFIG="$BACKUP_DIR/$backup_name" ;;
      "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml") BKP_WAZUH_CONFIG="$BACKUP_DIR/$backup_name" ;;
      "$REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml") BKP_WAZUH_DASHBOARD_BASE="$BACKUP_DIR/$backup_name" ;;
      "$REPO_ROOT/public/wazuh-console/index.html") BKP_PUBLIC_REDIRECT="$BACKUP_DIR/$backup_name" ;;
    esac
  fi
done

echo
echo "=== 5. Write verified dashboard config ==="
mkdir -p "$REPO_ROOT/wazuh-dashboard-config/wazuh"

INDEXER_HOST="${INDEXER_HOST:-$INDEXER_CONTAINER}"
MANAGER_HOST="${MANAGER_HOST:-$MANAGER_CONTAINER}"
MANAGER_IP="$(
  docker inspect -f "{{with index .NetworkSettings.Networks \"$MANAGER_PRIMARY_NETWORK\"}}{{.IPAddress}}{{end}}" "$MANAGER_CONTAINER" 2>/dev/null || true
)"

if [ -n "$MANAGER_IP" ]; then
  MANAGER_HOST="$MANAGER_IP"
fi

ROOT_CA_LOCAL="$REPO_ROOT/wazuh-certs/root-ca.pem"
DASHBOARD_CERT_LOCAL="$REPO_ROOT/wazuh-certs/wazuh.dashboard.pem"
DASHBOARD_KEY_LOCAL="$REPO_ROOT/wazuh-certs/wazuh.dashboard-key.pem"

SERVER_SSL_ENABLED="false"
if [ -r "$DASHBOARD_CERT_LOCAL" ] && [ -r "$DASHBOARD_KEY_LOCAL" ]; then
  SERVER_SSL_ENABLED="true"
fi

OPENSEARCH_CA_LINE=""
if [ -r "$ROOT_CA_LOCAL" ]; then
  OPENSEARCH_CA_LINE='opensearch.ssl.certificateAuthorities: ["/usr/share/wazuh-dashboard/config/certs/root-ca.pem"]'
fi

cat > "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml" <<EOF
server.host: "0.0.0.0"
server.port: 5601
server.ssl.enabled: $SERVER_SSL_ENABLED

opensearch.hosts: ["https://$INDEXER_HOST:9200"]
opensearch.username: "$INDEXER_USERNAME"
opensearch.password: "$INDEXER_PASSWORD"
opensearch.ssl.verificationMode: none
$OPENSEARCH_CA_LINE
opensearch.requestHeadersWhitelist: ["securitytenant","Authorization"]

opensearch_security.multitenancy.enabled: false
opensearch_security.readonly_mode.roles: ["kibana_read_only"]

uiSettings.overrides.defaultRoute: /app/wazuh
EOF

if [ "$SERVER_SSL_ENABLED" = "true" ]; then
  cat >> "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml" <<EOF
server.ssl.certificate: "/usr/share/wazuh-dashboard/config/certs/dashboard.pem"
server.ssl.key: "/usr/share/wazuh-dashboard/config/certs/dashboard-key.pem"
EOF
fi

cat > "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml" <<EOF
hosts:
  - default:
      url: https://$MANAGER_HOST
      port: 55000
      username: "$API_USERNAME"
      password: "$API_PASSWORD"
      run_as: false

pattern: wazuh-alerts-*
checks.pattern: true
checks.template: true
checks.api: true
checks.setup: true
checks.metaFields: true
timeout: 20000
api.selector: true
ip.selector: true
EOF

mkdir -p "$REPO_ROOT/wazuh-dashboard"
cp "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml" \
  "$REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml"

echo "--- opensearch_dashboards.yml (masked) ---"
sed -n '1,220p' "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml" | mask_stream
echo
echo "--- wazuh.yml (masked) ---"
sed -n '1,220p' "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml" | mask_stream
echo
echo "Synced legacy dashboard base config: $REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml"
echo
echo "Manager host selected for dashboard: $MANAGER_HOST"

create_dashboard_container() {
  local publish_host="$1"
  local binds=(
    -v "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro"
    -v "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro"
  )

  if [ -r "$ROOT_CA_LOCAL" ]; then
    binds+=(-v "$ROOT_CA_LOCAL:/usr/share/wazuh-dashboard/config/certs/root-ca.pem:ro")
  fi

  if [ "$SERVER_SSL_ENABLED" = "true" ]; then
    binds+=(-v "$DASHBOARD_CERT_LOCAL:/usr/share/wazuh-dashboard/config/certs/dashboard.pem:ro")
    binds+=(-v "$DASHBOARD_KEY_LOCAL:/usr/share/wazuh-dashboard/config/certs/dashboard-key.pem:ro")
  fi

  docker rm -f "$DASHBOARD_CONTAINER" >/dev/null 2>&1 || true
  docker run -d \
    --name "$DASHBOARD_CONTAINER" \
    --network "$INDEXER_PRIMARY_NETWORK" \
    --restart unless-stopped \
    -p "$publish_host:5601:5601" \
    "${binds[@]}" \
    wazuh/wazuh-dashboard:4.7.0

  if [ "$MANAGER_PRIMARY_NETWORK" != "$INDEXER_PRIMARY_NETWORK" ]; then
    docker network connect "$MANAGER_PRIMARY_NETWORK" "$DASHBOARD_CONTAINER" >/dev/null 2>&1 || true
  fi
}

wait_for_dashboard_ready() {
  local body_http="$TMP_DIR/dashboard-http.out"
  local body_https="$TMP_DIR/dashboard-https.out"
  local ready="no"
  local last_http="000"
  local last_https="000"

  for _ in $(seq 1 48); do
    last_http="$(curl -sS -o "$body_http" -w "%{http_code}" http://127.0.0.1:5601/ 2>/dev/null || true)"
    last_https="$(curl -k -sS -o "$body_https" -w "%{http_code}" https://127.0.0.1:5601/ 2>/dev/null || true)"
    echo "HTTP probe: $last_http | HTTPS probe: $last_https"

    if ! grep -qi "server is not ready yet" "$body_http" 2>/dev/null; then
      if echo "$last_http" | grep -Eq '^(200|302|401)$'; then
        ready="yes"
        break
      fi
    fi

    if ! grep -qi "server is not ready yet" "$body_https" 2>/dev/null; then
      if echo "$last_https" | grep -Eq '^(200|302|401)$'; then
        ready="yes"
        break
      fi
    fi

    sleep 10
  done

  READY_HTTP_CODE="$last_http"
  READY_HTTPS_CODE="$last_https"
  DASHBOARD_READY="$ready"
}

echo
echo "=== 6. Recreate dashboard for local-only validation ==="
create_dashboard_container "127.0.0.1"
wait_for_dashboard_ready

echo
echo "=== 7. Local readiness result ==="
echo "Dashboard ready: $DASHBOARD_READY"
echo "HTTP code: $READY_HTTP_CODE"
echo "HTTPS code: $READY_HTTPS_CODE"
echo "--- Dashboard page preview (HTTP) ---"
sed -n '1,80p' "$TMP_DIR/dashboard-http.out" | mask_stream || true
echo
echo "--- Dashboard logs tail ---"
docker logs --tail 250 "$DASHBOARD_CONTAINER" 2>&1 | tee "$TMP_DIR/dashboard-after-repair.logs" | mask_stream || true

if [ "$DASHBOARD_READY" != "yes" ]; then
  echo
  echo "ERROR: dashboard is still not ready on localhost. Refusing to expose it publicly."
  exit 1
fi

PUBLIC_BIND_HOST="${PUBLIC_BIND_HOST:-0.0.0.0}"
PUBLIC_BASE_URL_DEFAULT="http://10.50.35.186:5601"
if [ "$SERVER_SSL_ENABLED" = "true" ]; then
  PUBLIC_BASE_URL_DEFAULT="https://10.50.35.186:5601"
fi
PUBLIC_BASE_URL="${PUBLIC_BASE_URL:-$PUBLIC_BASE_URL_DEFAULT}"
if [ "${EXPOSE_PUBLICLY:-true}" = "true" ]; then
  echo
  echo "=== 8. Recreate dashboard for public access ==="
  create_dashboard_container "$PUBLIC_BIND_HOST"
  sleep 15
  READY_HTTP_CODE="$(curl -sS -o "$TMP_DIR/dashboard-http-public.out" -w "%{http_code}" http://127.0.0.1:5601/ 2>/dev/null || true)"
  echo "Public-bind localhost probe -> HTTP $READY_HTTP_CODE"
  sed -n '1,80p' "$TMP_DIR/dashboard-http-public.out" | mask_stream || true
fi

echo
echo "=== 9. Update CyberSOC redirect page ==="
mkdir -p "$REPO_ROOT/public/wazuh-console"
cat > "$REPO_ROOT/public/wazuh-console/index.html" <<EOF
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Wazuh Analyst Console</title>
  <meta http-equiv="refresh" content="1; url=$PUBLIC_BASE_URL">
  <style>
    body { margin:0; background:#020617; color:#e2e8f0; font-family:Arial,sans-serif; display:grid; place-items:center; min-height:100vh; }
    .card { max-width:760px; border:1px solid rgba(34,211,238,.25); background:#0f172a; border-radius:24px; padding:32px; box-shadow:0 30px 90px rgba(0,0,0,.4); }
    h1 { margin:0 0 12px; color:white; }
    p { color:#94a3b8; line-height:1.5; }
    a { color:#22d3ee; font-weight:700; }
    .pill { display:inline-block; border:1px solid rgba(34,211,238,.35); color:#67e8f9; border-radius:999px; padding:6px 12px; font-size:12px; letter-spacing:.14em; text-transform:uppercase; }
  </style>
</head>
<body>
  <div class="card">
    <div class="pill">CyberSOC Analyst Console</div>
    <h1>Opening Wazuh Dashboard</h1>
    <p>Wazuh Dashboard is the analyst console for Wazuh-native telemetry, alerts, agents, vulnerability detection, SCA, FIM, rules, decoders, and log analysis.</p>
    <p>CyberSOC remains the command portal for incidents, SOAR approvals, CERT/GRC, reports, evidence, and executive dashboards.</p>
    <p><a href="$PUBLIC_BASE_URL">Open Wazuh Dashboard</a></p>
  </div>
</body>
</html>
EOF

echo
echo "=== 10. Update CyberSOC integration registry ==="
POSTGRES_CONTAINER="$(first_postgres_container)"
if [ -n "$POSTGRES_CONTAINER" ]; then
  docker exec "$POSTGRES_CONTAINER" sh -lc "psql -v ON_ERROR_STOP=1 -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" <<'SQL'
update soc_integration_config
set base_url = '$PUBLIC_BASE_URL',
    status = 'configured',
    health_state = 'healthy',
    warning = null,
    last_checked_at = now(),
    last_success_at = now(),
    updated_at = now()
where integration_id = 'wazuh-dashboard';

select integration_id, integration_name, base_url, status, health_state, warning
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL" 2>&1 | mask_stream || true
else
  echo "WARNING: no running postgres container matched '$POSTGRES_CONTAINER_HINT'. Registry update skipped."
fi

echo
echo "=== 11. Verify CyberSOC redirect and bundle hygiene ==="
curl -k -sS -I https://127.0.0.1/wazuh-console/ 2>/dev/null | sed -n '1,20p' | mask_stream || true
rg -n "SecretPassword|MyS3cr37P450r|kibanaserver|wazuh-wui|INDEXER_PASSWORD|API_PASSWORD|DASHBOARD_PASSWORD" dist public src 2>/dev/null || true

write_summary_lines "$SUMMARY" \
  "GENERATED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")" \
  "REPAIRED_DASHBOARD_CONTAINER=$DASHBOARD_CONTAINER" \
  "INDEXER_CONTAINER=$INDEXER_CONTAINER" \
  "MANAGER_CONTAINER=$MANAGER_CONTAINER" \
  "INDEXER_USERNAME_SOURCE=${INDEXER_USERNAME_SOURCE:-unknown}" \
  "INDEXER_PASSWORD_SOURCE=${INDEXER_PASSWORD_SOURCE:-unknown}" \
  "INDEXER_PASSWORD_MASKED=$(mask_value "${INDEXER_PASSWORD:-}")" \
  "API_USERNAME_SOURCE=${API_USERNAME_SOURCE:-unknown}" \
  "API_PASSWORD_SOURCE=${API_PASSWORD_SOURCE:-unknown}" \
  "API_PASSWORD_MASKED=$(mask_value "${API_PASSWORD:-}")" \
  "WAZUH_TEMPLATE_PRESENT=$WAZUH_TEMPLATE_PRESENT" \
  "WAZUH_ALERT_INDICES_PRESENT=$WAZUH_ALERT_INDICES_PRESENT" \
  "INDEXER_PRIMARY_NETWORK=$INDEXER_PRIMARY_NETWORK" \
  "MANAGER_PRIMARY_NETWORK=$MANAGER_PRIMARY_NETWORK" \
  "DASHBOARD_READY=$DASHBOARD_READY" \
  "HTTP_CODE=$READY_HTTP_CODE" \
  "HTTPS_CODE=$READY_HTTPS_CODE" \
  "PUBLIC_BASE_URL=$PUBLIC_BASE_URL" \
  "BACKUP_DIR=$BACKUP_DIR" \
  "BACKUP_OPENSEARCH_CONFIG=$BKP_OPENSEARCH_CONFIG" \
  "BACKUP_WAZUH_CONFIG=$BKP_WAZUH_CONFIG" \
  "BACKUP_WAZUH_DASHBOARD_BASE=$BKP_WAZUH_DASHBOARD_BASE" \
  "BACKUP_PUBLIC_REDIRECT=$BKP_PUBLIC_REDIRECT" \
  "LOG_FILE=$LOG"

{
  echo
  echo "Rollback:"
  echo "docker rm -f $DASHBOARD_CONTAINER"
  if [ -n "$BKP_OPENSEARCH_CONFIG" ]; then
    echo "cp $BKP_OPENSEARCH_CONFIG $REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml"
  fi
  if [ -n "$BKP_WAZUH_CONFIG" ]; then
    echo "cp $BKP_WAZUH_CONFIG $REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml"
  fi
  if [ -n "$BKP_WAZUH_DASHBOARD_BASE" ]; then
    echo "cp $BKP_WAZUH_DASHBOARD_BASE $REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml"
  fi
  if [ -n "$BKP_PUBLIC_REDIRECT" ]; then
    echo "cp $BKP_PUBLIC_REDIRECT $REPO_ROOT/public/wazuh-console/index.html"
  fi
  echo "Recreate the previous dashboard container if required."
  echo "Do not touch Wazuh indexer or manager data volumes."
} >> "$SUMMARY"

echo
echo "============================================================"
echo "Repair complete."
echo "Log saved to: $LOG"
echo "Summary saved to: $SUMMARY"
echo "Dashboard URL: $PUBLIC_BASE_URL"
echo "============================================================"
