#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-manager-ossec-recovery-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-manager-ossec-recovery-$TS.log"
LATEST="$OUT_DIR/wazuh-manager-ossec-recovery-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
MANAGER_IMAGE="wazuh/wazuh-manager:4.7.0"

echo "============================================================"
echo "Recover Wazuh Manager ossec.conf and API"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

if ! docker ps -a --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Manager container not found: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Backup current broken ossec.conf ==="

docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.broken.current" 2>/dev/null || true

if [ -f "$BACKUP_DIR/ossec.conf.broken.current" ]; then
  echo "Current ossec.conf size:"
  wc -c "$BACKUP_DIR/ossec.conf.broken.current" || true
  echo
  echo "First 40 lines:"
  sed -n '1,40p' "$BACKUP_DIR/ossec.conf.broken.current" || true
fi

echo
echo "=== 3. Validate current ossec.conf ==="

python3 - <<PY || true
from pathlib import Path
import xml.etree.ElementTree as ET

p = Path("$BACKUP_DIR/ossec.conf.broken.current")
if not p.exists():
    print("Current ossec.conf could not be copied.")
else:
    try:
        ET.parse(p)
        print("CURRENT_VALID=yes")
    except Exception as e:
        print("CURRENT_VALID=no")
        print(f"XML error: {e}")
PY

echo
echo "=== 4. Find a valid ossec.conf backup ==="

CANDIDATE_LIST="$BACKUP_DIR/ossec-conf-candidates.txt"
: > "$CANDIDATE_LIST"

find backups reports -type f 2>/dev/null \
  \( -name 'ossec.conf*' -o -name '*.ossec.conf' \) \
  | grep -v "$BACKUP_DIR" \
  | sort -r \
  >> "$CANDIDATE_LIST" || true

VALID_CONF=""

while IFS= read -r candidate; do
  [ -f "$candidate" ] || continue

  if python3 - "$candidate" <<'PY'
import sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
    if root.tag != "ossec_config":
        sys.exit(2)
    sys.exit(0)
except Exception:
    sys.exit(1)
PY
  then
    VALID_CONF="$candidate"
    break
  fi
done < "$CANDIDATE_LIST"

if [ -n "$VALID_CONF" ]; then
  echo "Found valid backup:"
  echo "$VALID_CONF"
  cp "$VALID_CONF" "$BACKUP_DIR/ossec.conf.selected.valid"
else
  echo "No valid backup found in backups/reports."
fi

echo
echo "=== 5. If no valid backup, extract clean default from local Wazuh image ==="

if [ -z "$VALID_CONF" ]; then
  if ! docker image inspect "$MANAGER_IMAGE" >/dev/null 2>&1; then
    echo "ERROR: Local image not found: $MANAGER_IMAGE"
    echo "Cannot extract default ossec.conf because server is offline."
    exit 1
  fi

  TMP_CONTAINER="wazuh-manager-default-extract-$TS"
  docker rm -f "$TMP_CONTAINER" 2>/dev/null || true

  docker create --name "$TMP_CONTAINER" "$MANAGER_IMAGE" >/dev/null
  docker cp "$TMP_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.default.from.image"
  docker rm -f "$TMP_CONTAINER" >/dev/null

  if python3 - "$BACKUP_DIR/ossec.conf.default.from.image" <<'PY'
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
assert root.tag == "ossec_config"
PY
  then
    VALID_CONF="$BACKUP_DIR/ossec.conf.default.from.image"
    echo "Using clean default ossec.conf extracted from image."
  else
    echo "ERROR: Extracted default ossec.conf is not valid."
    exit 1
  fi
fi

echo
echo "=== 6. Remove any broken CyberSOC syslog block from selected config ==="

CLEAN_CONF="$BACKUP_DIR/ossec.conf.clean.selected"

python3 - "$VALID_CONF" "$CLEAN_CONF" <<'PY'
from pathlib import Path
import sys
import re
import xml.etree.ElementTree as ET

src = Path(sys.argv[1])
dst = Path(sys.argv[2])

s = src.read_text(errors="replace")

# Remove previous managed syslog block if present.
s = re.sub(
    r"\s*<!-- CyberSOC managed syslog source onboarding start -->.*?<!-- CyberSOC managed syslog source onboarding end -->\s*",
    "\n",
    s,
    flags=re.S,
)

# Validate final XML.
dst.write_text(s)
root = ET.parse(dst).getroot()
if root.tag != "ossec_config":
    raise SystemExit("Invalid root element after cleanup")
print("Clean selected ossec.conf validated.")
PY

echo
echo "=== 7. Install recovered ossec.conf into Wazuh Manager ==="

docker cp "$CLEAN_CONF" "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf"

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
chown root:wazuh /var/ossec/etc/ossec.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/ossec.conf 2>/dev/null || true
echo "--- installed ossec.conf first lines ---"
sed -n "1,35p" /var/ossec/etc/ossec.conf
' || true

echo
echo "=== 8. Restart Wazuh Manager container ==="

docker restart "$MANAGER_CONTAINER"

echo "Waiting for manager startup..."
sleep 75

echo
echo "=== 9. Check Wazuh services inside manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- recent ossec errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|wazuh-db|wazuh-apid" /var/ossec/logs/ossec.log 2>/dev/null | tail -80 || true
' | tee "$BACKUP_DIR/manager-status-after-recovery.txt" || true

echo
echo "=== 10. Verify Manager API from host ==="

API_CODE="$(curl -k -s -o /tmp/wazuh-manager-api-recovered.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $API_CODE"
cat /tmp/wazuh-manager-api-recovered.out 2>/dev/null || true
echo

echo
echo "=== 11. Container health after recovery ==="

docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$API_CODE" = "401" ] || [ "$API_CODE" = "200" ]; then
  echo "SUCCESS: Wazuh Manager API recovered."
  echo "Expected unauthenticated response is HTTP 401."
  echo
  echo "Next step:"
  echo "  ./fix-wazuh-api-offline-final.sh"
else
  echo "FAILED: Wazuh Manager API is still not reachable."
  echo
  echo "Paste this focused output:"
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
