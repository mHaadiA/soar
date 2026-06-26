#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-index-template"
BACKUP_DIR="backups/wazuh-index-template-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/fix-wazuh-alerts-index-template-$TS.log"
LATEST="$OUT_DIR/fix-wazuh-alerts-index-template-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
INDEXER_URL="https://127.0.0.1:9200"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"

echo "============================================================"
echo "Fix Wazuh alerts index template: wazuh-alerts-*"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|indexer|dashboard|manager' || true

echo
echo "=== 2. Read Indexer credentials from opensearch_dashboards.yml ==="

if [ ! -f "$OPENSEARCH_CFG" ]; then
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
fi

INDEXER_USER="$(python3 - <<PY
from pathlib import Path
import re
s = Path("$OPENSEARCH_CFG").read_text(errors="ignore")
m = re.search(r"opensearch\.username\s*:\s*[\"']?([^\"'\n]+)", s)
print(m.group(1).strip() if m else "")
PY
)"

INDEXER_PASS="$(python3 - <<PY
from pathlib import Path
import re
s = Path("$OPENSEARCH_CFG").read_text(errors="ignore")
m = re.search(r"opensearch\.password\s*:\s*[\"']?([^\"'\n]+)", s)
print(m.group(1).strip() if m else "")
PY
)"

if [ -z "$INDEXER_USER" ] || [ -z "$INDEXER_PASS" ]; then
  echo "ERROR: Could not parse Indexer credentials."
  exit 1
fi

echo "Indexer user detected: $INDEXER_USER"
echo "Password not printed."

echo
echo "=== 3. Check Indexer health ==="

curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_cluster/health?pretty" | tee "$BACKUP_DIR/indexer-health-before.json" || true

echo
echo "=== 4. Check current Wazuh templates and alert indices ==="

echo "--- Existing legacy templates ---"
curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_cat/templates/wazuh*?v" || true

echo
echo "--- Existing composable templates ---"
curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_index_template/wazuh*?pretty" | head -c 3000 || true
echo

echo
echo "--- Existing wazuh-alerts indices ---"
curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_cat/indices/wazuh-alerts-*?v" || true

echo
echo "=== 5. Locate Wazuh/Filebeat template inside Manager ==="

TEMPLATE_IN_CONTAINER="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
for f in \
  /etc/filebeat/wazuh-template.json \
  /usr/share/filebeat/wazuh-template.json \
  /var/ossec/etc/wazuh-template.json
do
  [ -f "$f" ] && { echo "$f"; exit 0; }
done

find /etc/filebeat /usr/share/filebeat /var/ossec -type f 2>/dev/null \
  \( -name "wazuh-template.json" -o -name "*template*.json" \) \
  | head -n 1
' || true
)"

if [ -z "$TEMPLATE_IN_CONTAINER" ]; then
  echo "ERROR: Could not find Wazuh template JSON inside manager."
  echo "Run this for diagnostics:"
  echo "docker exec $MANAGER_CONTAINER sh -lc 'find /etc/filebeat /usr/share/filebeat /var/ossec -type f -iname \"*template*.json\" 2>/dev/null'"
  exit 1
fi

echo "Template found:"
echo "$TEMPLATE_IN_CONTAINER"

docker cp "$MANAGER_CONTAINER:$TEMPLATE_IN_CONTAINER" "$BACKUP_DIR/wazuh-template.original.json"

echo
echo "=== 6. Prepare compatibility template for wazuh-alerts-* ==="

python3 - <<PY
import json
from pathlib import Path

src = Path("$BACKUP_DIR/wazuh-template.original.json")
dst = Path("$BACKUP_DIR/wazuh-template.compat.json")

data = json.loads(src.read_text(errors="replace"))

# Legacy Wazuh/Filebeat template normally has index_patterns at top level.
patterns = data.get("index_patterns")

if isinstance(patterns, str):
    patterns = [patterns]

if not isinstance(patterns, list):
    patterns = []

for p in ["wazuh-alerts-*", "wazuh-alerts-4.x-*"]:
    if p not in patterns:
        patterns.insert(0, p)

data["index_patterns"] = patterns

dst.write_text(json.dumps(data, indent=2))
print("Prepared compatibility template with index_patterns:")
for p in patterns:
    print(" -", p)
PY

echo
echo "=== 7. Load official Wazuh legacy template ==="

HTTP_CODE="$(
curl -k -s -o "$BACKUP_DIR/load-template-wazuh.response.json" \
  -w "%{http_code}" \
  -u "$INDEXER_USER:$INDEXER_PASS" \
  -H 'Content-Type: application/json' \
  -XPUT "$INDEXER_URL/_template/wazuh" \
  --data-binary @"$BACKUP_DIR/wazuh-template.original.json" || true
)"

echo "PUT /_template/wazuh HTTP $HTTP_CODE"
cat "$BACKUP_DIR/load-template-wazuh.response.json" || true
echo

if [ "$HTTP_CODE" != "200" ] && [ "$HTTP_CODE" != "201" ]; then
  echo "WARN: Official template load returned HTTP $HTTP_CODE. Continuing with compatibility template."
fi

echo
echo "=== 8. Load compatibility template for wazuh-alerts-* ==="

HTTP_CODE2="$(
curl -k -s -o "$BACKUP_DIR/load-template-wazuh-alerts-compat.response.json" \
  -w "%{http_code}" \
  -u "$INDEXER_USER:$INDEXER_PASS" \
  -H 'Content-Type: application/json' \
  -XPUT "$INDEXER_URL/_template/wazuh-alerts-compat" \
  --data-binary @"$BACKUP_DIR/wazuh-template.compat.json" || true
)"

echo "PUT /_template/wazuh-alerts-compat HTTP $HTTP_CODE2"
cat "$BACKUP_DIR/load-template-wazuh-alerts-compat.response.json" || true
echo

if [ "$HTTP_CODE2" != "200" ] && [ "$HTTP_CODE2" != "201" ]; then
  echo "ERROR: Compatibility template load failed."
  exit 1
fi

echo
echo "=== 9. Verify templates after load ==="

echo "--- Legacy templates ---"
curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_cat/templates/wazuh*?v" || true

echo
echo "--- Template details preview ---"
curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" "$INDEXER_URL/_template/wazuh-alerts-compat?pretty" | head -c 2500 || true
echo

echo
echo "=== 10. Restart Wazuh Dashboard ==="

docker restart "$DASHBOARD_CONTAINER"

echo "Waiting for Wazuh Dashboard startup..."
sleep 45

echo
echo "=== 11. Verify Dashboard HTTP ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-template-check.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 300 /tmp/wazuh-dashboard-template-check.out || true
echo

echo
echo "=== 12. Important Dashboard logs ==="

docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "template|index-pattern|wazuh-alerts|error|fatal|not ready|Wazuh API|No template" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Now open Wazuh Dashboard:"
echo "http://10.50.35.186:5601/"
echo
echo "Expected:"
echo "- API connection: OK"
echo "- API version: OK"
echo "- Alerts index pattern: OK or warning only if no alert data exists yet"
echo
echo "Important:"
echo "This script does not create fake alerts. It only loads the missing index template."
echo "Real data will appear after agents/syslog sources generate matching Wazuh alerts."
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
