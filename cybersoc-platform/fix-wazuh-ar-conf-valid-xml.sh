#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-ar-conf-valid-xml-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-ar-conf-valid-xml-$TS.log"
LATEST="$OUT_DIR/wazuh-ar-conf-valid-xml-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

echo "============================================================"
echo "Fix Wazuh etc/shared/ar.conf as valid XML"
echo "============================================================"

echo
echo "=== 1. Current Wazuh manager status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

echo
echo "=== 2. Backup current config/shared files ==="
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.before" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/shared" "$BACKUP_DIR/shared.before" 2>/dev/null || true
docker logs --tail 300 "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.logs.before.txt" 2>&1 || true

echo
echo "=== 3. Replace ar.conf with minimal valid XML ==="

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
set -e

mkdir -p /var/ossec/etc/shared

cat > /var/ossec/etc/shared/ar.conf <<ARCONF
<agent_config>
</agent_config>
ARCONF

# Keep agent.conf as valid XML too. Empty files may be parsed by some Wazuh paths.
cat > /var/ossec/etc/shared/agent.conf <<AGENTCONF
<agent_config>
</agent_config>
AGENTCONF

# merged.mg can exist as an empty generated placeholder.
touch /var/ossec/etc/shared/merged.mg

# Make config readable by Wazuh processes.
chown -R root:wazuh /var/ossec/etc/shared 2>/dev/null || true
chmod 750 /var/ossec/etc/shared 2>/dev/null || true
chmod 640 /var/ossec/etc/shared/ar.conf /var/ossec/etc/shared/agent.conf /var/ossec/etc/shared/merged.mg 2>/dev/null || true

# Also ensure ossec.conf itself is readable.
chown root:wazuh /var/ossec/etc/ossec.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/ossec.conf 2>/dev/null || chmod 644 /var/ossec/etc/ossec.conf 2>/dev/null || true

echo "--- shared directory ---"
ls -lah /var/ossec/etc/shared

echo
echo "--- ar.conf ---"
cat /var/ossec/etc/shared/ar.conf

echo
echo "--- agent.conf ---"
cat /var/ossec/etc/shared/agent.conf

echo
echo "--- ossec.conf permissions ---"
ls -lah /var/ossec/etc/ossec.conf
'

echo
echo "=== 4. Validate XML files with Python ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import xml.etree.ElementTree as ET

for p in [
    "/var/ossec/etc/ossec.conf",
    "/var/ossec/etc/shared/ar.conf",
    "/var/ossec/etc/shared/agent.conf",
]:
    root = ET.parse(p).getroot()
    print("%s XML_ROOT=%s" % (p, root.tag))
PYCODE
'

echo
echo "=== 5. Run Wazuh config test if available ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
set +e

if [ -x /var/ossec/bin/wazuh-analysisd ]; then
  /var/ossec/bin/wazuh-analysisd -t 2>&1 || true
fi

if [ -x /var/ossec/bin/wazuh-logtest ]; then
  echo | /var/ossec/bin/wazuh-logtest -t 2>&1 || true
fi
'

echo
echo "=== 6. Start Wazuh Manager services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
set +e

echo "--- stopping any partial services ---"
/var/ossec/bin/wazuh-control stop 2>/dev/null || true
sleep 8

echo
echo "--- starting services ---"
/var/ossec/bin/wazuh-control start
RC=$?
echo "wazuh-control start rc=$RC"

sleep 45

echo
echo "--- status after start ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- recent important logs ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|ar.conf|agent.conf|wazuh-db|wazuh-apid|api" /var/ossec/logs/ossec.log 2>/dev/null | tail -160 || true
' | tee "$BACKUP_DIR/start-after-valid-ar-conf.txt" || true

echo
echo "=== 7. Verify Wazuh API inside manager ==="

API_LOCAL="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import ssl, urllib.request
ctx = ssl._create_unverified_context()
try:
    r = urllib.request.urlopen("https://127.0.0.1:55000/", context=ctx, timeout=8)
    print("LOCAL_API_HTTP=%s" % r.status)
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("LOCAL_API_HTTP=401")
    else:
        print("LOCAL_API_ERROR=%s" % msg)
PYCODE
' || true
)"

echo "$API_LOCAL"

echo
echo "=== 8. Final container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if echo "$API_LOCAL" | grep -Eq 'LOCAL_API_HTTP=(200|401)'; then
  echo "SUCCESS: Wazuh Manager API is running."
  echo
  echo "Next run:"
  echo "  ./reset-wazuh-api-user-and-force-dashboard.sh"
else
  echo "FAILED: Wazuh API is still not running."
  echo
  echo "Please paste:"
  echo "docker exec $MANAGER_CONTAINER sh -lc '/var/ossec/bin/wazuh-control status; tail -n 220 /var/ossec/logs/ossec.log; ls -lah /var/ossec/etc/shared; cat /var/ossec/etc/shared/ar.conf'"
fi
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"

if ! echo "$API_LOCAL" | grep -Eq 'LOCAL_API_HTTP=(200|401)'; then
  exit 1
fi
