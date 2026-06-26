#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/source-onboarding"
BACKUP_DIR="backups/wazuh-syslog-source-onboarding-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/enable-wazuh-syslog-sources-$TS.log"
LATEST="$OUT_DIR/enable-wazuh-syslog-sources-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"

# Allowed source networks. Adjust if needed before running.
SYSLOG_ALLOWED_IPS="${SYSLOG_ALLOWED_IPS:-10.0.0.0/8,172.16.0.0/12,192.168.0.0/16}"

# Externally exposed port. Use 514 for standard syslog.
EXTERNAL_SYSLOG_PORT="${EXTERNAL_SYSLOG_PORT:-514}"

echo "============================================================"
echo "Enable Wazuh Syslog Source Onboarding"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|indexer|manager|dashboard' || true

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh manager container not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Backup Wazuh manager ossec.conf ==="

docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.before-syslog.bak"

echo "Backup saved: $BACKUP_DIR/ossec.conf.before-syslog.bak"

echo
echo "=== 3. Patch Wazuh manager ossec.conf for syslog UDP/TCP ==="

docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" /tmp/ossec.conf.wazuh-syslog

python3 - <<PY
from pathlib import Path

p = Path("/tmp/ossec.conf.wazuh-syslog")
s = p.read_text()

start = "<!-- CyberSOC managed syslog source onboarding start -->"
end = "<!-- CyberSOC managed syslog source onboarding end -->"

while start in s and end in s:
    a = s.index(start)
    b = s.index(end) + len(end)
    s = s[:a] + s[b:]

allowed = "${SYSLOG_ALLOWED_IPS}".split(",")

allowed_xml = "\n".join(f"    <allowed-ips>{ip.strip()}</allowed-ips>" for ip in allowed if ip.strip())

block = f"""
  {start}

  <!-- UDP syslog sources: firewalls, routers, switches, WAF, NDR, apps -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>udp</protocol>
{allowed_xml}
  </remote>

  <!-- TCP syslog sources: devices that support reliable syslog over TCP -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>tcp</protocol>
{allowed_xml}
  </remote>

  {end}
"""

if "</ossec_config>" not in s:
    raise SystemExit("ERROR: </ossec_config> not found in ossec.conf")

s = s.replace("</ossec_config>", block + "\n</ossec_config>")
p.write_text(s)
PY

docker cp /tmp/ossec.conf.wazuh-syslog "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf"

echo "Patched ossec.conf with syslog listener blocks."
echo "Allowed source networks: $SYSLOG_ALLOWED_IPS"

echo
echo "=== 4. Restart Wazuh manager ==="

docker restart "$MANAGER_CONTAINER"

echo "Waiting for Wazuh manager..."
sleep 35

echo
echo "=== 5. Verify Wazuh manager started cleanly ==="

docker logs --tail 120 "$MANAGER_CONTAINER" 2>&1 | grep -Ei "error|invalid|remote|syslog|listening|ossec" || true

echo
echo "=== 6. Detect manager container IP/network ==="

MANAGER_IP="$(docker inspect "$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Wazuh manager container IP."
  exit 1
fi

echo "Wazuh manager container IP: $MANAGER_IP"

echo
echo "=== 7. Add host firewall/NAT rules for external syslog ==="
echo "External syslog port: $EXTERNAL_SYSLOG_PORT"
echo "Forwarding to Wazuh manager container: $MANAGER_IP:514"

sudo iptables -t nat -C PREROUTING -p udp --dport "$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "$MANAGER_IP:514" 2>/dev/null || \
sudo iptables -t nat -A PREROUTING -p udp --dport "$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "$MANAGER_IP:514"

sudo iptables -t nat -C PREROUTING -p tcp --dport "$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "$MANAGER_IP:514" 2>/dev/null || \
sudo iptables -t nat -A PREROUTING -p tcp --dport "$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "$MANAGER_IP:514"

sudo iptables -C FORWARD -p udp -d "$MANAGER_IP" --dport 514 -j ACCEPT 2>/dev/null || \
sudo iptables -A FORWARD -p udp -d "$MANAGER_IP" --dport 514 -j ACCEPT

sudo iptables -C FORWARD -p tcp -d "$MANAGER_IP" --dport 514 -j ACCEPT 2>/dev/null || \
sudo iptables -A FORWARD -p tcp -d "$MANAGER_IP" --dport 514 -j ACCEPT

echo "NAT rules added."

echo
echo "=== 8. Save reapply script for NAT rules after reboot ==="

cat > reapply-wazuh-syslog-nat.sh <<NAT
#!/usr/bin/env bash
set -euo pipefail

MANAGER_CONTAINER="$MANAGER_CONTAINER"
EXTERNAL_SYSLOG_PORT="$EXTERNAL_SYSLOG_PORT"

MANAGER_IP="\$(docker inspect "\$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"

if [ -z "\$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Wazuh manager container IP."
  exit 1
fi

sudo iptables -t nat -C PREROUTING -p udp --dport "\$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "\$MANAGER_IP:514" 2>/dev/null || \
sudo iptables -t nat -A PREROUTING -p udp --dport "\$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "\$MANAGER_IP:514"

sudo iptables -t nat -C PREROUTING -p tcp --dport "\$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "\$MANAGER_IP:514" 2>/dev/null || \
sudo iptables -t nat -A PREROUTING -p tcp --dport "\$EXTERNAL_SYSLOG_PORT" -j DNAT --to-destination "\$MANAGER_IP:514"

sudo iptables -C FORWARD -p udp -d "\$MANAGER_IP" --dport 514 -j ACCEPT 2>/dev/null || \
sudo iptables -A FORWARD -p udp -d "\$MANAGER_IP" --dport 514 -j ACCEPT

sudo iptables -C FORWARD -p tcp -d "\$MANAGER_IP" --dport 514 -j ACCEPT 2>/dev/null || \
sudo iptables -A FORWARD -p tcp -d "\$MANAGER_IP" --dport 514 -j ACCEPT

echo "Reapplied Wazuh syslog NAT to \$MANAGER_IP:514"
NAT

chmod +x reapply-wazuh-syslog-nat.sh

echo
echo "=== 9. Send local test syslog event ==="

TEST_MSG="CyberSOC-Wazuh-Syslog-Onboarding-Test failed password for invalid user admin from 10.10.10.10 port 4444 ssh2"

if command -v logger >/dev/null 2>&1; then
  logger -n 127.0.0.1 -P 514 -d "$TEST_MSG" || true
  echo "Sent UDP test event with logger to 127.0.0.1:514"
else
  echo "logger command not available; skipping local test event"
fi

sleep 10

echo
echo "=== 10. Check recent Wazuh archives/alerts inside manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- archives.log recent syslog test lines ---"
grep -i "CyberSOC-Wazuh-Syslog-Onboarding-Test" /var/ossec/logs/archives/archives.log 2>/dev/null | tail -5 || true

echo
echo "--- alerts.log recent syslog test lines ---"
grep -i "CyberSOC-Wazuh-Syslog-Onboarding-Test" /var/ossec/logs/alerts/alerts.log 2>/dev/null | tail -5 || true
' || true

echo
echo "=== 11. Check Wazuh Indexer alert count ==="

if [ -f wazuh-dashboard-config/opensearch_dashboards.yml ]; then
  INDEXER_USER="$(awk -F: '/opensearch.username/ {gsub(/[ \"'\''"]/,"",$2); print $2; exit}' wazuh-dashboard-config/opensearch_dashboards.yml || true)"
  INDEXER_PASS="$(awk -F: '/opensearch.password/ {sub(/^[[:space:]]*/,"",$2); gsub(/^["'\''"]|["'\''"]$/,"",$2); print $2; exit}' wazuh-dashboard-config/opensearch_dashboards.yml || true)"

  if [ -n "$INDEXER_USER" ] && [ -n "$INDEXER_PASS" ]; then
    curl -k -s -u "$INDEXER_USER:$INDEXER_PASS" \
      "https://127.0.0.1:9200/wazuh-alerts-*/_count?pretty" || true
    echo
  else
    echo "Indexer credentials not parsed; skipping index count."
  fi
fi

cat > "$OUT_DIR/source-onboarding-instructions-latest.txt" <<INFO
Wazuh syslog source onboarding enabled.

Configure devices to send syslog to:

  Server: 10.50.35.186
  Port:   $EXTERNAL_SYSLOG_PORT
  Protocol: UDP first, TCP optional

Allowed source networks configured in Wazuh:
  $SYSLOG_ALLOWED_IPS

Examples:
- Firewall / router / switch / WAF:
  Remote syslog server: 10.50.35.186
  Port: $EXTERNAL_SYSLOG_PORT
  Protocol: UDP
  Format: default syslog / RFC3164

After adding a source:
1. Generate a test event from the device.
2. Open Wazuh Dashboard:
   http://10.50.35.186:5601/
3. Search last 15 minutes in Discover / Security Events.
4. Open SIEM/SOAR UI:
   http://10.50.35.186:8088/
5. Refresh Live Wazuh Data.

If the server reboots, reapply NAT:
  cd /home/sajjad/cybersoc-platform
  ./reapply-wazuh-syslog-nat.sh
INFO

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Wazuh syslog source onboarding enabled."
echo
echo "Configure devices:"
echo "  Syslog server: 10.50.35.186"
echo "  Port: $EXTERNAL_SYSLOG_PORT"
echo "  Protocol: UDP"
echo
echo "Instructions:"
echo "$OUT_DIR/source-onboarding-instructions-latest.txt"
echo
echo "Log:"
echo "$LATEST"
echo "============================================================"
