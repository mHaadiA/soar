#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-data-pipeline"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/wazuh-data-pipeline-$TS.log"
LATEST="$OUT_DIR/wazuh-data-pipeline-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
COMMAND_UI="http://127.0.0.1:8088"

OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

echo "============================================================"
echo "Verify Wazuh data pipeline and CyberSOC 8088 readiness"
echo "============================================================"

echo
echo "=== 1. Container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|cybersoc|command|8088|manager|indexer|dashboard' || true

echo
echo "=== 2. Wazuh Manager services ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control status 2>/dev/null || true
'

echo
echo "=== 3. Wazuh Manager API unauthenticated check ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
"$PY" - <<PYCODE
import ssl, urllib.request
ctx=ssl._create_unverified_context()
try:
    r=urllib.request.urlopen("https://127.0.0.1:55000/", context=ctx, timeout=8)
    print("LOCAL_API_HTTP=%s" % r.status)
except Exception as e:
    msg=str(e)
    if "HTTP Error 401" in msg:
        print("LOCAL_API_HTTP=401 expected protected API")
    else:
        print("LOCAL_API_ERROR=%s" % msg)
PYCODE
'

echo
echo "=== 4. Indexer health ==="

INDEXER_USER="$(awk -F: '/opensearch.username/ {gsub(/[ \"'\''"]/,"",$2); print $2; exit}' "$OPENSEARCH_CFG" || true)"
INDEXER_PASS="$(awk -F: '/opensearch.password/ {sub(/^[[:space:]]*/,"",$2); gsub(/^["'\''"]|["'\''"]$/,"",$2); print $2; exit}' "$OPENSEARCH_CFG" || true)"

if [ -z "$INDEXER_USER" ] || [ -z "$INDEXER_PASS" ]; then
  echo "ERROR: Could not parse Indexer credentials from $OPENSEARCH_CFG"
else
  curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" https://127.0.0.1:9200/_cluster/health?pretty || true
fi

echo
echo "=== 5. Existing Wazuh alert indices ==="
if [ -n "${INDEXER_USER:-}" ] && [ -n "${INDEXER_PASS:-}" ]; then
  curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "https://127.0.0.1:9200/_cat/indices/wazuh-alerts-*?v" || true
fi

echo
echo "=== 6. Filebeat status inside Wazuh Manager ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- filebeat process ---"
ps -ef | grep -i filebeat | grep -v grep || true

echo
echo "--- filebeat config ---"
ls -lah /etc/filebeat 2>/dev/null || true

echo
echo "--- recent filebeat logs if present ---"
find /var/log /usr/share/filebeat /var/lib/filebeat -type f -iname "*filebeat*.log" 2>/dev/null | head -10 | while read f; do
  echo "--- $f ---"
  tail -n 40 "$f" 2>/dev/null || true
done
'

echo
echo "=== 7. Wazuh alerts files inside manager ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
ls -lah /var/ossec/logs/alerts 2>/dev/null || true

echo
echo "--- alerts.json latest ---"
tail -n 5 /var/ossec/logs/alerts/alerts.json 2>/dev/null || true

echo
echo "--- alerts.log latest ---"
tail -n 20 /var/ossec/logs/alerts/alerts.log 2>/dev/null || true
'

echo
echo "=== 8. Generate local test event inside Wazuh Manager ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
TEST_MSG="CyberSOC Wazuh pipeline test failed password for invalid user admin from 10.10.10.10 port 4444 ssh2"

echo "$TEST_MSG" >> /var/ossec/logs/active-responses.log 2>/dev/null || true
logger "$TEST_MSG" 2>/dev/null || true

echo "Test event submitted locally. Waiting 15 seconds..."
sleep 15

echo
echo "--- Search recent alerts for CyberSOC test ---"
grep -Ri "CyberSOC Wazuh pipeline test" /var/ossec/logs/alerts /var/ossec/logs/archives 2>/dev/null | tail -20 || true
'

echo
echo "=== 9. Recheck Wazuh alert indices after test ==="
if [ -n "${INDEXER_USER:-}" ] && [ -n "${INDEXER_PASS:-}" ]; then
  curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "https://127.0.0.1:9200/_cat/indices/wazuh-alerts-*?v" || true

  echo
  echo "--- Latest Wazuh alerts search ---"
  curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" \
    -H 'Content-Type: application/json' \
    -XPOST "https://127.0.0.1:9200/wazuh-alerts-*/_search?pretty" \
    -d '{"size":3,"sort":[{"timestamp":{"order":"desc","unmapped_type":"date"}}],"query":{"match_all":{}}}' \
    | head -c 2500 || true
  echo
fi

echo
echo "=== 10. CyberSOC 8088 API overview ==="
curl -s "$COMMAND_UI/cybersoc-api/overview" | head -c 2500 || true
echo

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Verification completed."
echo
echo "Open:"
echo "http://10.50.35.186:8088/"
echo
echo "If alert indices remain 0, the next action is to onboard a real agent or syslog source."
echo
echo "Log:"
echo "$LATEST"
echo "============================================================"
