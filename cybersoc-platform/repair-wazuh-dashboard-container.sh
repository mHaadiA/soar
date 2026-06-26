#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/repair-wazuh-dashboard-container-latest.log"
exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

# Override these if your Wazuh deployment uses different credentials:
INDEXER_USERNAME="${INDEXER_USERNAME:-admin}"
INDEXER_PASSWORD="${INDEXER_PASSWORD:-SecretPassword}"

API_USERNAME="${API_USERNAME:-wazuh-wui}"
API_PASSWORD="${API_PASSWORD:-MyS3cr37P450r.*-}"

echo "============================================================"
echo "Repair Wazuh Dashboard container"
echo "============================================================"

echo
echo "=== 1. Validate existing Wazuh Manager/Indexer ==="

docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER" || {
  echo "ERROR: Indexer not running: $INDEXER_CONTAINER"
  exit 1
}

docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER" || {
  echo "ERROR: Manager not running: $MANAGER_CONTAINER"
  exit 1
}

NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect Docker network."
  exit 1
fi

echo "Detected network: $NETWORK"

echo
echo "=== 2. Test indexer credentials from host ==="

CODE="$(curl -k -s -o /tmp/indexer-auth-test.out -w "%{http_code}" -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" https://127.0.0.1:9200/ || true)"
echo "Indexer auth test HTTP $CODE"
head -c 500 /tmp/indexer-auth-test.out || true
echo

if [ "$CODE" = "401" ] || [ "$CODE" = "403" ]; then
  echo
  echo "ERROR: Indexer credentials are not accepted."
  echo "Run with correct credentials, for example:"
  echo "INDEXER_USERNAME='admin' INDEXER_PASSWORD='your-real-password' ./repair-wazuh-dashboard-container.sh"
  exit 1
fi

echo
echo "=== 3. Create dashboard config using actual container names ==="

mkdir -p wazuh-dashboard-config

cat > wazuh-dashboard-config/opensearch_dashboards.yml <<YAML
server.host: 0.0.0.0
server.port: 5601

opensearch.hosts: ["https://$INDEXER_CONTAINER:9200"]
opensearch.username: "$INDEXER_USERNAME"
opensearch.password: "$INDEXER_PASSWORD"
opensearch.ssl.verificationMode: none
opensearch.requestHeadersWhitelist: ["securitytenant","Authorization"]

opensearch_security.multitenancy.enabled: false
opensearch_security.readonly_mode.roles: ["kibana_read_only"]

server.ssl.enabled: false
uiSettings.overrides.defaultRoute: /app/wazuh
YAML

echo "Dashboard config written to wazuh-dashboard-config/opensearch_dashboards.yml"

echo
echo "=== 4. Recreate Wazuh Dashboard container ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -e INDEXER_URL="https://$INDEXER_CONTAINER:9200" \
  -e INDEXER_USERNAME="$INDEXER_USERNAME" \
  -e INDEXER_PASSWORD="$INDEXER_PASSWORD" \
  -e WAZUH_API_URL="https://$MANAGER_CONTAINER:55000" \
  -e API_USERNAME="$API_USERNAME" \
  -e API_PASSWORD="$API_PASSWORD" \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  wazuh/wazuh-dashboard:4.7.0

echo "Waiting for dashboard boot..."
sleep 45

echo
echo "=== 5. Dashboard logs ==="
docker logs --tail 200 "$DASHBOARD_CONTAINER" || true

echo
echo "=== 6. Verify dashboard readiness ==="

READY="no"

for i in $(seq 1 30); do
  BODY="$(curl -s http://127.0.0.1:5601/ || true)"
  CODE="$(curl -s -o /tmp/wazuh-ready.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"

  echo "Attempt $i: HTTP $CODE"

  if echo "$BODY" | grep -qi "Wazuh\|OpenSearch Dashboards\|login"; then
    READY="yes"
    break
  fi

  if echo "$BODY" | grep -qi "server is not ready yet"; then
    echo "Still not ready..."
  fi

  sleep 10
done

echo
echo "=== 7. Final page preview ==="
head -c 800 /tmp/wazuh-ready.out || true
echo

echo
echo "=== 8. Update CyberSOC integration registry ==="

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_integration_config
set base_url = 'http://10.50.35.186:5601',
    status = case when '$READY' = 'yes' then 'configured' else 'partial' end,
    health_state = case when '$READY' = 'yes' then 'healthy' else 'watch' end,
    warning = case when '$READY' = 'yes' then null else 'Wazuh Dashboard container is running but dashboard is still not ready. Check indexer/API credentials and container logs.' end,
    updated_at = now(),
    last_checked_at = now()
where integration_id = 'wazuh-dashboard';

select integration_id, integration_name, base_url, status, health_state, warning
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL

echo
echo "============================================================"
if [ "$READY" = "yes" ]; then
  echo "Wazuh Dashboard appears ready."
  echo "Open: http://10.50.35.186:5601/"
else
  echo "Wazuh Dashboard is still not ready."
  echo "Most likely cause: wrong INDEXER_PASSWORD / API_PASSWORD or indexer security not initialized."
  echo "Review: docker logs cybersoc-wazuh-dashboard-1"
fi
echo "Log saved to: $LOG"
echo "============================================================"
