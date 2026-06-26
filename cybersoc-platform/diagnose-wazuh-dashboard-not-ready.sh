#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/wazuh-dashboard-not-ready-diagnosis-latest.log"
exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Diagnose Wazuh Dashboard: server is not ready yet"
echo "============================================================"

echo
echo "=== 1. Containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Networks ==="
for c in cybersoc-platform-wazuh-indexer-1 cybersoc-wazuh-manager-1 cybersoc-wazuh-dashboard-1; do
  echo
  echo "--- $c ---"
  docker inspect "$c" --format '{{json .NetworkSettings.Networks}}' 2>/dev/null | python3 -m json.tool || true
done

echo
echo "=== 3. Dashboard logs ==="
docker logs --tail 200 cybersoc-wazuh-dashboard-1 2>&1 || true

echo
echo "=== 4. Dashboard config inside container ==="
docker exec cybersoc-wazuh-dashboard-1 sh -lc '
echo "--- /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml ---"
sed -n "1,200p" /usr/share/wazuh-dashboard/config/opensearch_dashboards.yml 2>/dev/null || true

echo
echo "--- env, secrets masked ---"
env | grep -Ei "INDEXER|WAZUH|DASHBOARD|API" | sed -E "s/(PASSWORD|KEY|TOKEN|SECRET)=.*/\1=****/g" || true
' || true

echo
echo "=== 5. Host reachability checks ==="
curl -k -s -o /tmp/indexer-host.out -w "Indexer host https://127.0.0.1:9200 HTTP %{http_code}\n" https://127.0.0.1:9200/ || true
head -c 500 /tmp/indexer-host.out || true
echo

curl -k -s -o /tmp/manager-api-host.out -w "Manager API host https://127.0.0.1:55000 HTTP %{http_code}\n" https://127.0.0.1:55000/ || true
head -c 500 /tmp/manager-api-host.out || true
echo

curl -s -o /tmp/dashboard-host.out -w "Dashboard host http://127.0.0.1:5601 HTTP %{http_code}\n" http://127.0.0.1:5601/ || true
head -c 500 /tmp/dashboard-host.out || true
echo

echo
echo "=== 6. Network DNS/connectivity from a temporary container ==="

NETWORK="$(
  docker inspect cybersoc-platform-wazuh-indexer-1 \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1
)"

echo "Detected network: ${NETWORK:-not-found}"

if [ -n "${NETWORK:-}" ]; then
  docker run --rm --network "$NETWORK" curlimages/curl:8.10.1 sh -lc '
    echo "--- DNS/HTTP to indexer by actual container name ---"
    curl -k -s -o /tmp/a.out -w "https://cybersoc-platform-wazuh-indexer-1:9200 HTTP %{http_code}\n" https://cybersoc-platform-wazuh-indexer-1:9200/ || true
    head -c 300 /tmp/a.out || true
    echo

    echo "--- DNS/HTTP to indexer by alias wazuh-indexer ---"
    curl -k -s -o /tmp/b.out -w "https://wazuh-indexer:9200 HTTP %{http_code}\n" https://wazuh-indexer:9200/ || true
    head -c 300 /tmp/b.out || true
    echo

    echo "--- DNS/HTTP to manager API by actual container name ---"
    curl -k -s -o /tmp/c.out -w "https://cybersoc-wazuh-manager-1:55000 HTTP %{http_code}\n" https://cybersoc-wazuh-manager-1:55000/ || true
    head -c 300 /tmp/c.out || true
    echo
  ' || true
fi

echo
echo "============================================================"
echo "Diagnosis completed."
echo "Log saved to: $LOG"
echo "============================================================"
