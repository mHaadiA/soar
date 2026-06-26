#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/final-wazuh-dashboard-repair-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/final-wazuh-dashboard-repair-$TS.log"
LATEST="$OUT_DIR/final-wazuh-dashboard-repair-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

INDEXER_USERNAME="${INDEXER_USERNAME:-admin}"
INDEXER_PASSWORD="${INDEXER_PASSWORD:-${WAZUH_INDEXER_PASSWORD:-SecretPassword}}"

API_USERNAME="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
API_PASSWORD="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

echo "============================================================"
echo "Final repair: Wazuh Dashboard server is not ready yet"
echo "============================================================"

echo
echo "=== 1. Show Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Validate Manager and Indexer are running ==="

docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER" || {
  echo "ERROR: Indexer is not running: $INDEXER_CONTAINER"
  exit 1
}

docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER" || {
  echo "ERROR: Manager is not running: $MANAGER_CONTAINER"
  exit 1
}

NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

INDEXER_IP="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

echo "Network: $NETWORK"
echo "Indexer IP: $INDEXER_IP"
echo "Manager IP: $MANAGER_IP"

if [ -z "$NETWORK" ] || [ -z "$INDEXER_IP" ] || [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Docker network/IPs."
  exit 1
fi

echo
echo "=== 3. Test Indexer authentication ==="
echo "Indexer username: $INDEXER_USERNAME"
echo "Indexer password: not printed"

INDEXER_CODE="$(
  curl -k -s \
    -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" \
    -o /tmp/wazuh-indexer-auth.out \
    -w "%{http_code}" \
    "https://127.0.0.1:9200/" || true
)"

echo "Indexer auth HTTP: $INDEXER_CODE"
head -c 500 /tmp/wazuh-indexer-auth.out || true
echo

if [ "$INDEXER_CODE" != "200" ]; then
  echo
  echo "ERROR: Indexer authentication failed."
  echo "Wazuh Dashboard cannot become ready until the Indexer username/password are correct."
  echo
  echo "Rerun this script with the real Indexer password, for example:"
  echo "INDEXER_USERNAME='admin' INDEXER_PASSWORD='YOUR_REAL_INDEXER_PASSWORD' ./final-repair-wazuh-dashboard-not-ready.sh"
  echo
  echo "Search your deployment files for the password without printing it publicly:"
  echo "grep -Rni \"INDEXER_PASSWORD\\|WAZUH_INDEXER_PASSWORD\\|admin\" docker-compose*.yml .env* wazuh* 2>/dev/null"
  exit 1
fi

echo
echo "=== 4. Check Indexer cluster health ==="

curl -k -s \
  -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" \
  "https://127.0.0.1:9200/_cluster/health?pretty" \
  | tee /tmp/wazuh-indexer-health.out || true

echo
echo "=== 5. Test Wazuh Manager API reachability ==="

MANAGER_CODE="$(
  curl -k -s \
    -o /tmp/wazuh-manager-api.out \
    -w "%{http_code}" \
    "https://127.0.0.1:55000/" || true
)"

echo "Manager API HTTP: $MANAGER_CODE"
head -c 500 /tmp/wazuh-manager-api.out || true
echo

echo
echo "=== 6. Write clean Wazuh Dashboard configs ==="

mkdir -p wazuh-dashboard-config/wazuh

if [ -f wazuh-dashboard-config/opensearch_dashboards.yml ]; then
  cp wazuh-dashboard-config/opensearch_dashboards.yml "$BACKUP_DIR/opensearch_dashboards.yml.bak"
fi

cat > wazuh-dashboard-config/opensearch_dashboards.yml <<YAML
server.host: "0.0.0.0"
server.port: 5601
server.ssl.enabled: false

opensearch.hosts: ["https://$INDEXER_IP:9200"]
opensearch.username: "$INDEXER_USERNAME"
opensearch.password: "$INDEXER_PASSWORD"
opensearch.ssl.verificationMode: none
opensearch.requestHeadersWhitelist: ["securitytenant","Authorization"]

opensearch_security.multitenancy.enabled: false
opensearch_security.readonly_mode.roles: ["kibana_read_only"]

uiSettings.overrides.defaultRoute: /app/wazuh
YAML

cat > wazuh-dashboard-config/wazuh/wazuh.yml <<YAML
hosts:
  - default:
      url: https://$MANAGER_IP
      port: 55000
      username: "$API_USERNAME"
      password: "$API_PASSWORD"
      run_as: false
YAML

echo "Created:"
echo "- wazuh-dashboard-config/opensearch_dashboards.yml"
echo "- wazuh-dashboard-config/wazuh/wazuh.yml"
echo "Secrets are in local server config only, not frontend."

echo
echo "=== 7. Recreate Wazuh Dashboard container ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  wazuh/wazuh-dashboard:4.7.0

echo "Waiting for dashboard boot..."
sleep 30

echo
echo "=== 8. Wait for dashboard readiness ==="

READY="no"

for i in $(seq 1 36); do
  CODE="$(curl -s -o /tmp/wazuh-dashboard-ready.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
  BODY="$(cat /tmp/wazuh-dashboard-ready.out 2>/dev/null || true)"

  echo "Attempt $i/36: HTTP $CODE"

  if echo "$BODY" | grep -qi "server is not ready yet"; then
    echo "Dashboard says: server is not ready yet"
  fi

  if echo "$BODY" | grep -Eiq "Wazuh|OpenSearch Dashboards|login|Loading"; then
    READY="yes"
    break
  fi

  sleep 10
done

echo
echo "=== 9. Dashboard page preview ==="
head -c 1200 /tmp/wazuh-dashboard-ready.out || true
echo

echo
echo "=== 10. Dashboard logs ==="
docker logs --tail 250 "$DASHBOARD_CONTAINER" || true

echo
echo "=== 11. Update CyberSOC integration registry ==="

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
    last_checked_at = now(),
    warning = case
      when '$READY' = 'yes' then null
      else 'Wazuh Dashboard container is running but not ready. Check dashboard logs, indexer auth, Wazuh API auth, and OpenSearch security indices.'
    end,
    updated_at = now()
where integration_id = 'wazuh-dashboard';

select integration_id, integration_name, base_url, status, health_state, warning
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$READY" = "yes" ]; then
  echo "SUCCESS: Wazuh Dashboard appears ready."
  echo "Open: http://10.50.35.186:5601/"
else
  echo "NOT READY: Wazuh Dashboard is still not ready."
  echo
  echo "Most likely remaining causes:"
  echo "1. Wazuh API username/password are wrong."
  echo "2. OpenSearch security index is unhealthy."
  echo "3. Dashboard plugin cannot initialize Wazuh API host."
  echo "4. Version/config mismatch."
  echo
  echo "Next command to share:"
  echo "docker logs --tail 300 cybersoc-wazuh-dashboard-1"
fi
echo
echo "Log saved to: $LATEST"
echo "============================================================"
