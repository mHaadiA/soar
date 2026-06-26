#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-syslog"
BACKUP_DIR="backups/wazuh-syslog-listener-mounted-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/configure-wazuh-syslog-listener-mounted-$TS.log"
LATEST="$OUT_DIR/configure-wazuh-syslog-listener-mounted-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
SYSLOG_ALLOWED_IPS="${SYSLOG_ALLOWED_IPS:-10.0.0.0/8,172.16.0.0/12,192.168.0.0/16}"

echo "============================================================"
echo "Configure Wazuh syslog listener for mounted ossec.conf"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|indexer|dashboard' || true

echo
echo "=== 2. Detect host-mounted ossec.conf ==="

MOUNT_LINE="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .Mounts}}{{println .Source "|" .Destination "|" .RW}}{{end}}' \
  | awk -F'|' '$2=="/var/ossec/etc/ossec.conf"{print $0; exit}'
)"

if [ -n "$MOUNT_LINE" ]; then
  HOST_OSSEC_CONF="$(echo "$MOUNT_LINE" | awk -F'|' '{print $1}')"
  echo "Detected mounted ossec.conf:"
  echo "$HOST_OSSEC_CONF"
else
  HOST_OSSEC_CONF=""
  echo "No bind-mounted ossec.conf detected. Will patch through container stream fallback."
fi

echo
echo "=== 3. Backup current ossec.conf ==="

docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.before-syslog" 2>/dev/null || true

if [ -n "$HOST_OSSEC_CONF" ] && [ -f "$HOST_OSSEC_CONF" ]; then
  cp "$HOST_OSSEC_CONF" "$BACKUP_DIR/ossec.conf.host.before-syslog"
  SOURCE_CONF="$HOST_OSSEC_CONF"
else
  SOURCE_CONF="$BACKUP_DIR/ossec.conf.before-syslog"
fi

if [ ! -f "$SOURCE_CONF" ]; then
  echo "ERROR: Could not access ossec.conf."
  exit 1
fi

echo "Using source config:"
echo "$SOURCE_CONF"

echo
echo "=== 4. Patch ossec.conf safely on host/temp file ==="

PATCHED_CONF="$BACKUP_DIR/ossec.conf.after-syslog"

python3 - <<PY
from pathlib import Path
import re
import xml.etree.ElementTree as ET

src = Path("$SOURCE_CONF")
dst = Path("$PATCHED_CONF")

s = src.read_text(errors="replace")

start = "<!-- CyberSOC managed syslog listener start -->"
end = "<!-- CyberSOC managed syslog listener end -->"

s = re.sub(
    r"\s*" + re.escape(start) + r".*?" + re.escape(end) + r"\s*",
    "\n",
    s,
    flags=re.S,
)

allowed = [x.strip() for x in "$SYSLOG_ALLOWED_IPS".split(",") if x.strip()]
allowed_xml = "\n".join(f"    <allowed-ips>{ip}</allowed-ips>" for ip in allowed)

block = f"""
  {start}

  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>udp</protocol>
{allowed_xml}
  </remote>

  {end}
"""

if "</ossec_config>" not in s:
    raise SystemExit("ERROR: </ossec_config> not found")

s = s.replace("</ossec_config>", block + "\n</ossec_config>")
dst.write_text(s)

root = ET.parse(dst).getroot()
if root.tag != "ossec_config":
    raise SystemExit("ERROR: Invalid XML root after patch")

print("Patched ossec.conf is valid XML.")
print("Allowed syslog source IPs:")
for ip in allowed:
    print(" -", ip)
PY

echo
echo "=== 5. Install patched config ==="

if [ -n "$HOST_OSSEC_CONF" ] && [ -f "$HOST_OSSEC_CONF" ]; then
  cp "$PATCHED_CONF" "$HOST_OSSEC_CONF"
  echo "Patched host-mounted file directly:"
  echo "$HOST_OSSEC_CONF"
else
  echo "Patching inside container using stream write, not docker cp..."
  docker exec -i -u 0 "$MANAGER_CONTAINER" sh -lc 'cat > /var/ossec/etc/ossec.conf' < "$PATCHED_CONF"
fi

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
chown root:wazuh /var/ossec/etc/ossec.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/ossec.conf 2>/dev/null || true

echo "--- Managed syslog block now inside container ---"
grep -n -A18 -B3 "CyberSOC managed syslog listener" /var/ossec/etc/ossec.conf || true
'

echo
echo "=== 6. Restart Wazuh Manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 45

echo "--- Wazuh status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- internal listeners ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "514|1514|1515|55000|Proto" || true

echo
echo "--- recent syslog/config errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|syslog|remoted|514" /var/ossec/logs/ossec.log 2>/dev/null | tail -120 || true
'

echo
echo "=== 7. Verify host UDP 514 forwarder ==="
sudo ss -lnup | grep ':514' || true

echo
echo "=== 8. Send local syslog test ==="

if command -v socat >/dev/null 2>&1; then
  echo "CyberSOC syslog onboarding test from host $TS" | socat - UDP:127.0.0.1:514 || true
elif command -v logger >/dev/null 2>&1; then
  logger -n 127.0.0.1 -P 514 -d "CyberSOC syslog onboarding test from host $TS" || true
else
  echo "No socat/logger found for local test."
fi

sleep 10

echo
echo "=== 9. Search archives/alerts for test message ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- archives search ---"
grep -Ri "CyberSOC syslog onboarding test" /var/ossec/logs/archives 2>/dev/null | tail -20 || true

echo
echo "--- alerts search ---"
grep -Ri "CyberSOC syslog onboarding test" /var/ossec/logs/alerts 2>/dev/null | tail -20 || true
'

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Configure devices with:"
echo "  Syslog server: 10.50.35.186"
echo "  Protocol: UDP"
echo "  Port: 514"
echo
echo "Refresh:"
echo "  http://10.50.35.186:8088/"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
