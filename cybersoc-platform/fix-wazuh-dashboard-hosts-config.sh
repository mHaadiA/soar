#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/fix-wazuh-dashboard-hosts-config-latest.log"
exec > >(tee -a "$LOG") 2>&1

DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"

API_USERNAME="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh}}"
API_PASSWORD="${API_PASSWORD:-${WAZUH_API_PASSWORD:-wazuh}}"

INDEXER_USERNAME="${INDEXER_USERNAME:-admin}"
INDEXER_PASSWORD="${INDEXER_PASSWORD:-${WAZUH_INDEXER_PASSWORD:-admin}}"

echo "============================================================"
echo "Fix Wazuh Dashboard hosts/API configuration"
echo "============================================================"

echo
echo "=== 1. Containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Detect network/IPs ==="

INDEXER_NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

MANAGER_NETWORK="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

INDEXER_IP="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

echo "Indexer network: $INDEXER_NETWORK"
echo "Manager network: $MANAGER_NETWORK"
echo "Manager IP: $MANAGER_IP"
echo "Indexer IP: $INDEXER_IP"

if [ -z "$INDEXER_NETWORK" ] || [ -z "$MANAGER_NETWORK" ] || [ -z "$MANAGER_IP" ] || [ -z "$INDEXER_IP" ]; then
  echo "ERROR: Could not detect Wazuh network/IPs."
  exit 1
fi

echo
echo "=== 3. Verify Indexer auth ==="

CODE="$(
  curl -k -s \
    -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" \
    -o /tmp/indexer-auth.out \
    -w "%{http_code}" \
    https://127.0.0.1:9200/ || true
)"

echo "Indexer auth HTTP: $CODE"
head -c 500 /tmp/indexer-auth.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-auth.out 2>/dev/null; then
  echo
  echo "ERROR: Wazuh Indexer security is not initialized."
  echo "The dashboard will not become ready until the indexer security plugin is bootstrapped."
  exit 1
fi

if [ "$CODE" != "200" ]; then
  echo
  echo "ERROR: Indexer password is not accepted."
  echo "Dashboard will remain not ready until INDEXER_PASSWORD is correct."
  echo
  echo "Find the real value using:"
  echo "grep -Rni \"INDEXER_PASSWORD\\|WAZUH_INDEXER_PASSWORD\\|SecretPassword\" docker-compose*.yml .env* wazuh* 2>/dev/null"
  echo
  echo "Then rerun like:"
  echo "INDEXER_USERNAME=admin INDEXER_PASSWORD='REAL_PASSWORD' ./fix-wazuh-dashboard-hosts-config.sh"
  exit 1
fi

echo
echo "=== 4. Create clean dashboard config files ==="

mkdir -p wazuh-dashboard-config/wazuh

cat > wazuh-dashboard-config/opensearch_dashboards.yml <<YAML
server.host: "0.0.0.0"
server.port: 5601
server.ssl.enabled: false

opensearch.hosts: ["https://$INDEXER_CONTAINER:9200"]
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
      url: https://$MANAGER_CONTAINER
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
wazuh.monitoring.enabled: true
wazuh.monitoring.frequency: 900
wazuh.monitoring.shards: 2
wazuh.monitoring.replicas: 0
wazuh.monitoring.creation: d
wazuh.monitoring.pattern: wazuh-monitoring-*
cron.statistics.status: true
YAML

echo "Wrote:"
echo "  wazuh-dashboard-config/opensearch_dashboards.yml"
echo "  wazuh-dashboard-config/wazuh/wazuh.yml"

echo
echo "=== 5. Recreate dashboard container ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$INDEXER_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  wazuh/wazuh-dashboard:4.7.0

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER"
fi

echo "Waiting 60 seconds..."
sleep 60

echo
echo "=== 6. Readiness check ==="

for i in $(seq 1 24); do
  CODE="$(curl -s -o /tmp/wazuh-dashboard-page.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
  echo "Attempt $i: HTTP $CODE"

  if ! grep -qi "server is not ready yet" /tmp/wazuh-dashboard-page.out 2>/dev/null; then
    break
  fi

  sleep 10
done

echo
echo "=== 7. Page preview ==="
head -c 1000 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 8. Dashboard logs, important lines ==="
docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|security|auth|password|certificate|unable|not ready|indexer|opensearch|wazuh api|ECONN|No living" || true

echo
echo "=== 9. Full dashboard logs tail ==="
docker logs --tail 120 "$DASHBOARD_CONTAINER" || true

echo
echo "============================================================"
echo "Done."
echo "Open: http://10.50.35.186:5601/"
echo
echo "If it still says not ready, paste the lines from section 8."
echo "Log saved to: $LOG"
echo "============================================================"
