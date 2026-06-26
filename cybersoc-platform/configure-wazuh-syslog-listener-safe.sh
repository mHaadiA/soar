#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-syslog"
BACKUP_DIR="backups/wazuh-syslog-listener-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/configure-wazuh-syslog-listener-$TS.log"
LATEST="$OUT_DIR/configure-wazuh-syslog-listener-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

# Adjust this if you want to restrict to exact device IPs.
# Example:
# SYSLOG_ALLOWED_IPS="10.50.35.1,10.50.35.10,10.50.35.20" ./configure-wazuh-syslog-listener-safe.sh
SYSLOG_ALLOWED_IPS="${SYSLOG_ALLOWED_IPS:-10.0.0.0/8,172.16.0.0/12,192.168.0.0/16}"

echo "============================================================"
echo "Configure Wazuh syslog listener safely"
echo "============================================================"

echo
echo "=== 1. Current Wazuh Manager status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|indexer|dashboard' || true

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh Manager is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Backup current ossec.conf ==="
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.before-syslog"

echo
echo "=== 3. Patch ossec.conf with managed UDP syslog listener ==="

python3 - <<PY
from pathlib import Path
import re
import xml.etree.ElementTree as ET

src = Path("$BACKUP_DIR/ossec.conf.before-syslog")
dst = Path("$BACKUP_DIR/ossec.conf.after-syslog")

s = src.read_text(errors="replace")

start = "<!-- CyberSOC managed syslog listener start -->"
end = "<!-- CyberSOC managed syslog listener end -->"

# Remove old managed block if present.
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

  <!-- Receive syslog from firewalls, routers, switches, WAF, NDR and other network/security devices -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>udp</protocol>
{allowed_xml}
  </remote>

  {end}
"""

if "</ossec_config>" not in s:
    raise SystemExit("ERROR: </ossec_config> not found in ossec.conf")

s = s.replace("</ossec_config>", block + "\n</ossec_config>")

dst.write_text(s)

# XML sanity check before touching the running container.
root = ET.parse(dst).getroot()
if root.tag != "ossec_config":
    raise SystemExit("ERROR: Invalid ossec.conf root after patch")

print("Patched ossec.conf is valid XML.")
print("Allowed syslog source IPs:")
for ip in allowed:
    print(" -", ip)
PY

echo
echo "=== 4. Install patched ossec.conf ==="
docker cp "$BACKUP_DIR/ossec.conf.after-syslog" "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf"

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
chown root:wazuh /var/ossec/etc/ossec.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/ossec.conf 2>/dev/null || true

echo "--- Managed syslog block ---"
grep -n -A18 -B3 "CyberSOC managed syslog listener" /var/ossec/etc/ossec.conf || true
'

echo
echo "=== 5. Restart Wazuh Manager services ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 45
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- internal listeners ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "514|1514|1515|55000|Proto" || true

echo
echo "--- recent config/syslog errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|syslog|remoted|514" /var/ossec/logs/ossec.log 2>/dev/null | tail -120 || true
'

echo
echo "=== 6. Verify host UDP 514 forwarder ==="
sudo ss -lnup | grep ':514' || true

echo
echo "=== 7. Send local test syslog packet to host UDP 514 ==="
if command -v socat >/dev/null 2>&1; then
  echo "CyberSOC syslog onboarding test from host $(date)" | socat - UDP:127.0.0.1:514 || true
elif command -v logger >/dev/null 2>&1; then
  logger -n 127.0.0.1 -P 514 -d "CyberSOC syslog onboarding test from host $(date)" || true
else
  echo "No socat/logger available for local UDP test."
fi

sleep 10

echo
echo "=== 8. Search Wazuh archives/alerts for test message ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
grep -Ri "CyberSOC syslog onboarding test" /var/ossec/logs/archives /var/ossec/logs/alerts 2>/dev/null | tail -20 || true
'

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Now add sources on the actual devices:"
echo "  Syslog server: 10.50.35.186"
echo "  Protocol: UDP"
echo "  Port: 514"
echo
echo "Then check:"
echo "  Wazuh Dashboard: http://10.50.35.186:5601/"
echo "  CyberSOC 8088:   http://10.50.35.186:8088/"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
