#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-dashboard-container-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/deploy-wazuh-dashboard-container-$TS.log"
LATEST="$OUT_DIR/deploy-wazuh-dashboard-container-latest.log"
SUMMARY="$OUT_DIR/deploy-wazuh-dashboard-container-latest-summary.txt"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Deploy Wazuh Dashboard container"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

if ! docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER"; then
  echo "ERROR: Wazuh indexer container is not running: $INDEXER_CONTAINER"
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Detect Docker network ==="

NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect Docker network for $INDEXER_CONTAINER"
  exit 1
fi

echo "Detected network: $NETWORK"

echo
echo "=== 3. Detect credentials from .env if available ==="

# Defaults commonly used in Wazuh docker deployments. Override by exporting env vars before running.
INDEXER_USERNAME="${INDEXER_USERNAME:-${WAZUH_INDEXER_USERNAME:-admin}}"
INDEXER_PASSWORD="${INDEXER_PASSWORD:-${WAZUH_INDEXER_PASSWORD:-SecretPassword}}"

DASHBOARD_USERNAME="${DASHBOARD_USERNAME:-${WAZUH_DASHBOARD_USERNAME:-kibanaserver}}"
DASHBOARD_PASSWORD="${DASHBOARD_PASSWORD:-${WAZUH_DASHBOARD_PASSWORD:-kibanaserver}}"

API_USERNAME="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
API_PASSWORD="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

# Load from .env files only if variable names exist there. Do not print secrets.
for ENV_FILE in .env backend/.env wazuh.env; do
  if [ -f "$ENV_FILE" ]; then
    echo "Checking $ENV_FILE for Wazuh variables..."
    set +u
    # shellcheck disable=SC1090
    . "$ENV_FILE" || true
    set -u
  fi
done

INDEXER_USERNAME="${INDEXER_USERNAME:-${WAZUH_INDEXER_USERNAME:-admin}}"
INDEXER_PASSWORD="${INDEXER_PASSWORD:-${WAZUH_INDEXER_PASSWORD:-SecretPassword}}"
DASHBOARD_USERNAME="${DASHBOARD_USERNAME:-${WAZUH_DASHBOARD_USERNAME:-kibanaserver}}"
DASHBOARD_PASSWORD="${DASHBOARD_PASSWORD:-${WAZUH_DASHBOARD_PASSWORD:-kibanaserver}}"
API_USERNAME="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
API_PASSWORD="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

echo "Indexer username: $INDEXER_USERNAME"
echo "Dashboard service username: $DASHBOARD_USERNAME"
echo "Wazuh API username: $API_USERNAME"
echo "Secrets: not printed"

echo
echo "=== 4. Test indexer connectivity from host ==="

curl -k -s -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" \
  -o /tmp/wazuh-indexer-check.out \
  -w "Indexer host check HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

head -c 500 /tmp/wazuh-indexer-check.out || true
echo

echo
echo "=== 5. Create dashboard config ==="

mkdir -p wazuh-dashboard-config

cat > wazuh-dashboard-config/opensearch_dashboards.yml <<'YAML'
server.host: 0.0.0.0
server.port: 5601
opensearch.hosts: ["https://wazuh-indexer:9200"]
opensearch.ssl.verificationMode: none
opensearch.requestHeadersWhitelist: ["securitytenant","Authorization"]
opensearch_security.multitenancy.enabled: false
opensearch_security.readonly_mode.roles: ["kibana_read_only"]
server.ssl.enabled: false
uiSettings.overrides.defaultRoute: /app/wazuh
YAML

echo "Created wazuh-dashboard-config/opensearch_dashboards.yml"

echo
echo "=== 6. Stop old dashboard container if exists ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

echo
echo "=== 7. Start Wazuh Dashboard container ==="

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 127.0.0.1:5601:5601 \
  -e INDEXER_URL="https://wazuh-indexer:9200" \
  -e INDEXER_USERNAME="$INDEXER_USERNAME" \
  -e INDEXER_PASSWORD="$INDEXER_PASSWORD" \
  -e DASHBOARD_USERNAME="$DASHBOARD_USERNAME" \
  -e DASHBOARD_PASSWORD="$DASHBOARD_PASSWORD" \
  -e WAZUH_API_URL="https://cybersoc-wazuh-manager-1" \
  -e API_USERNAME="$API_USERNAME" \
  -e API_PASSWORD="$API_PASSWORD" \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  wazuh/wazuh-dashboard:4.7.0

echo "Waiting for Wazuh Dashboard to start..."
sleep 30

echo
echo "=== 8. Show dashboard logs ==="
docker logs --tail 120 "$DASHBOARD_CONTAINER" || true

echo
echo "=== 9. Verify Wazuh Dashboard on localhost:5601 ==="

for i in $(seq 1 20); do
  CODE="$(curl -k -s -o /tmp/wazuh-dashboard-check.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
  echo "Attempt $i: HTTP $CODE"
  if [ "$CODE" = "200" ] || [ "$CODE" = "302" ] || [ "$CODE" = "401" ]; then
    break
  fi
  sleep 5
done

head -c 800 /tmp/wazuh-dashboard-check.out || true
echo

echo
echo "=== 10. Ensure CyberSOC static Wazuh launch page exists ==="

mkdir -p public/wazuh-console

cat > public/wazuh-console/index.html <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Wazuh Analyst Console</title>
  <meta http-equiv="refresh" content="1; url=https://10.50.35.186:5601/">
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
    <p><a href="https://10.50.35.186:5601/">Open Wazuh Dashboard</a></p>
  </div>
</body>
</html>
HTML

echo
echo "=== 11. Register Wazuh Dashboard in CyberSOC DB ==="

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
create table if not exists soc_integration_config (
  integration_id text primary key,
  integration_name text not null,
  integration_type text not null,
  base_url text,
  status text not null default 'not_configured',
  health_state text not null default 'unknown',
  secret_required boolean not null default false,
  secret_configured boolean not null default false,
  last_checked_at timestamptz,
  last_success_at timestamptz,
  warning text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into soc_integration_config (
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  last_checked_at,
  last_success_at,
  warning,
  notes,
  updated_at
)
values (
  'wazuh-dashboard',
  'Wazuh Dashboard / Analyst Console',
  'analyst_console',
  'https://10.50.35.186:5601',
  'configured',
  'watch',
  true,
  false,
  now(),
  null,
  'Verify Wazuh Dashboard login, certificates, and credentials. Secrets must remain outside frontend.',
  'Primary analyst console for Wazuh alerts, agents, vulnerability detection, SCA, FIM, rules, decoders, and log analysis.',
  now()
)
on conflict (integration_id) do update set
  base_url = excluded.base_url,
  status = excluded.status,
  health_state = excluded.health_state,
  last_checked_at = now(),
  warning = excluded.warning,
  notes = excluded.notes,
  updated_at = now();

select integration_id, integration_name, base_url, status, health_state, warning
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL

echo
echo "=== 12. Rebuild CyberSOC frontend to include launch page ==="

npm run build

$COMPOSE up -d --build frontend

sleep 15

echo
echo "=== 13. Verify CyberSOC launch page ==="

curl -k -s -o /tmp/wazuh-console-page.out \
  -w "CyberSOC /wazuh-console/ HTTP %{http_code}\n" \
  https://127.0.0.1/wazuh-console/ || true

head -c 500 /tmp/wazuh-console-page.out || true
echo

cat > "$SUMMARY" <<SUMMARY
Wazuh Dashboard deployment summary

Dashboard container:
$DASHBOARD_CONTAINER

Dashboard URL:
https://10.50.35.186:5601/

CyberSOC launch page:
https://10.50.35.186/wazuh-console/

Detected Docker network:
$NETWORK

Notes:
- Wazuh Manager and Indexer were already running.
- This script started Wazuh Dashboard on host loopback port 5601.
- If external browser cannot reach :5601, publish 0.0.0.0:5601 or configure reverse proxy.
- Credentials are not printed or stored in frontend.
- If dashboard login fails, inspect Wazuh indexer and API credentials in the existing Wazuh deployment.
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Deployment completed."
echo "Summary: $SUMMARY"
echo "Log: $LATEST"
echo
echo "Open:"
echo "https://10.50.35.186/wazuh-console/"
echo "or"
echo "https://10.50.35.186:5601/"
echo "============================================================"
