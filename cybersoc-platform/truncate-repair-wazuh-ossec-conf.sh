#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-ossec-truncate-repair-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-ossec-truncate-repair-$TS.log"
LATEST="$OUT_DIR/wazuh-ossec-truncate-repair-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

echo "============================================================"
echo "Truncate-repair Wazuh Manager ossec.conf"
echo "============================================================"

echo
echo "=== 1. Current Wazuh manager state ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

echo
echo "=== 2. Copy current ossec.conf ==="
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.broken.current"

echo "Current file size:"
wc -c "$BACKUP_DIR/ossec.conf.broken.current"

echo
echo "=== 3. Inspect closing tags and tail ==="
grep -n "</ossec_config>" "$BACKUP_DIR/ossec.conf.broken.current" || true

echo
echo "--- Last 80 lines of broken config ---"
tail -n 80 "$BACKUP_DIR/ossec.conf.broken.current" || true

echo
echo "=== 4. Extract only the first valid ossec_config document ==="

python3 - "$BACKUP_DIR/ossec.conf.broken.current" "$BACKUP_DIR/ossec.conf.clean.truncated" "$BACKUP_DIR/ossec.conf.removed-junk" <<'PY'
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

src = Path(sys.argv[1])
clean = Path(sys.argv[2])
junk = Path(sys.argv[3])

s = src.read_text(errors="replace")

close_tag = "</ossec_config>"
idx = s.find(close_tag)

if idx == -1:
    raise SystemExit("ERROR: No </ossec_config> closing tag found. Cannot safely truncate.")

end = idx + len(close_tag)

clean_text = s[:end].rstrip() + "\n"
junk_text = s[end:].lstrip()

clean.write_text(clean_text)
junk.write_text(junk_text)

root = ET.parse(clean).getroot()
if root.tag != "ossec_config":
    raise SystemExit(f"ERROR: Unexpected XML root: {root.tag}")

print("Clean XML validated successfully.")
print(f"Original bytes: {len(s.encode())}")
print(f"Clean bytes:    {len(clean_text.encode())}")
print(f"Removed bytes:  {len(junk_text.encode())}")
PY

echo
echo "=== 5. Show removed junk preview ==="
if [ -s "$BACKUP_DIR/ossec.conf.removed-junk" ]; then
  sed -n '1,120p' "$BACKUP_DIR/ossec.conf.removed-junk" || true
else
  echo "No extra junk found after first closing tag."
fi

echo
echo "=== 6. Install repaired ossec.conf ==="
docker cp "$BACKUP_DIR/ossec.conf.clean.truncated" "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf"

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
chown root:wazuh /var/ossec/etc/ossec.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/ossec.conf 2>/dev/null || true

echo "--- Installed ossec.conf closing tags ---"
grep -n "</ossec_config>" /var/ossec/etc/ossec.conf || true

echo
echo "--- Installed ossec.conf tail ---"
tail -n 30 /var/ossec/etc/ossec.conf || true
'

echo
echo "=== 7. Restart Wazuh manager ==="
docker restart "$MANAGER_CONTAINER"

echo "Waiting for Wazuh manager startup..."
sleep 75

echo
echo "=== 8. Check Wazuh services ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- recent ossec errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|wazuh-db|wazuh-apid" /var/ossec/logs/ossec.log 2>/dev/null | tail -80 || true
' | tee "$BACKUP_DIR/status-after-repair.txt" || true

echo
echo "=== 9. Verify Manager API from host ==="
API_CODE="$(curl -k -s -o /tmp/wazuh-manager-api-after-truncate-repair.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $API_CODE"
cat /tmp/wazuh-manager-api-after-truncate-repair.out 2>/dev/null || true
echo

echo
echo "=== 10. Final manager container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$API_CODE" = "401" ] || [ "$API_CODE" = "200" ]; then
  echo "SUCCESS: Wazuh Manager API recovered."
  echo "Expected unauthenticated response is HTTP 401."
  echo
  echo "Next run:"
  echo "  ./fix-wazuh-api-offline-final.sh"
else
  echo "FAILED: Wazuh Manager API is still not reachable."
  echo
  echo "Paste:"
  echo "  docker logs --tail 250 $MANAGER_CONTAINER"
  echo "  docker exec $MANAGER_CONTAINER sh -lc '/var/ossec/bin/wazuh-control status; tail -n 120 /var/ossec/logs/ossec.log'"
fi
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"

if [ "$API_CODE" != "401" ] && [ "$API_CODE" != "200" ]; then
  exit 1
fi
