#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-forwarders"
BACKUP_DIR="backups/wazuh-forwarders-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-forwarders-$TS.log"
LATEST="$OUT_DIR/wazuh-forwarders-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

echo "============================================================"
echo "Fix Wazuh Agent/Syslog Host Forwarders"
echo "============================================================"

echo
echo "=== 1. Current Wazuh Manager status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|indexer|dashboard' || true

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh Manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' \
  | head -n 1
)"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Wazuh Manager container IP."
  exit 1
fi

echo "Current Wazuh Manager IP: $MANAGER_IP"

echo
echo "=== 2. Check Wazuh Manager internal ports ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- Wazuh services ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- Internal listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "1514|1515|55000|514|Proto" || true
'

echo
echo "=== 3. Show existing host listeners ==="

echo "--- TCP 1514/1515/55000 ---"
sudo ss -lntup | grep -E ':1514|:1515|:55000' || true

echo
echo "--- UDP 514 ---"
sudo ss -lnup | grep -E ':514' || true

echo
echo "=== 4. Stop old manual socat processes on Wazuh ports ==="

for port in 1514 1515; do
  PIDS="$(sudo lsof -ti tcp:$port 2>/dev/null || true)"
  if [ -n "$PIDS" ]; then
    echo "Stopping TCP port $port listeners: $PIDS"
    sudo kill $PIDS 2>/dev/null || true
  fi
done

PIDS_UDP_514="$(sudo lsof -ti udp:514 2>/dev/null || true)"
if [ -n "$PIDS_UDP_514" ]; then
  echo "Stopping UDP port 514 listeners: $PIDS_UDP_514"
  sudo kill $PIDS_UDP_514 2>/dev/null || true
fi

sleep 2

echo
echo "=== 5. Install/refresh systemd socat forwarders ==="

if ! command -v socat >/dev/null 2>&1; then
  echo "ERROR: socat is not installed."
  echo "Install it from your offline package repository or .deb bundle, then rerun."
  exit 1
fi

sudo tee /etc/systemd/system/cybersoc-wazuh-agent-1514.service >/dev/null <<SERVICE
[Unit]
Description=CyberSOC Wazuh Agent Forwarder TCP 1514
After=docker.service network-online.target
Requires=docker.service

[Service]
Type=simple
Restart=always
RestartSec=3
ExecStart=/bin/bash -lc 'IP=\$(docker inspect cybersoc-wazuh-manager-1 --format "{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}" | head -n 1); exec socat TCP-LISTEN:1514,fork,reuseaddr TCP:\$IP:1514'

[Install]
WantedBy=multi-user.target
SERVICE

sudo tee /etc/systemd/system/cybersoc-wazuh-auth-1515.service >/dev/null <<SERVICE
[Unit]
Description=CyberSOC Wazuh Enrollment Forwarder TCP 1515
After=docker.service network-online.target
Requires=docker.service

[Service]
Type=simple
Restart=always
RestartSec=3
ExecStart=/bin/bash -lc 'IP=\$(docker inspect cybersoc-wazuh-manager-1 --format "{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}" | head -n 1); exec socat TCP-LISTEN:1515,fork,reuseaddr TCP:\$IP:1515'

[Install]
WantedBy=multi-user.target
SERVICE

sudo tee /etc/systemd/system/cybersoc-wazuh-syslog-514.service >/dev/null <<SERVICE
[Unit]
Description=CyberSOC Wazuh Syslog Forwarder UDP 514
After=docker.service network-online.target
Requires=docker.service

[Service]
Type=simple
Restart=always
RestartSec=3
ExecStart=/bin/bash -lc 'IP=\$(docker inspect cybersoc-wazuh-manager-1 --format "{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}" | head -n 1); exec socat UDP-LISTEN:514,fork,reuseaddr UDP:\$IP:514'

[Install]
WantedBy=multi-user.target
SERVICE

sudo systemctl daemon-reload

sudo systemctl enable cybersoc-wazuh-agent-1514.service
sudo systemctl enable cybersoc-wazuh-auth-1515.service
sudo systemctl enable cybersoc-wazuh-syslog-514.service

sudo systemctl restart cybersoc-wazuh-agent-1514.service
sudo systemctl restart cybersoc-wazuh-auth-1515.service
sudo systemctl restart cybersoc-wazuh-syslog-514.service

sleep 3

echo
echo "=== 6. Verify forwarders ==="

sudo systemctl --no-pager --full status cybersoc-wazuh-agent-1514.service | sed -n '1,18p' || true
sudo systemctl --no-pager --full status cybersoc-wazuh-auth-1515.service | sed -n '1,18p' || true
sudo systemctl --no-pager --full status cybersoc-wazuh-syslog-514.service | sed -n '1,18p' || true

echo
echo "--- Host listening ports after repair ---"
sudo ss -lntup | grep -E ':1514|:1515' || true
sudo ss -lnup | grep -E ':514' || true

echo
echo "=== 7. Optional firewall allow rules ==="

if command -v ufw >/dev/null 2>&1; then
  sudo ufw allow 1514/tcp || true
  sudo ufw allow 1515/tcp || true
  sudo ufw allow 514/udp || true
  sudo ufw status || true
else
  echo "ufw not installed or not used. Skipping."
fi

echo
echo "=== 8. Test local TCP connectivity ==="

timeout 3 bash -lc 'cat < /dev/null > /dev/tcp/127.0.0.1/1514' && echo "PASS: TCP 1514 reachable" || echo "WARN: TCP 1514 test failed"
timeout 3 bash -lc 'cat < /dev/null > /dev/tcp/127.0.0.1/1515' && echo "PASS: TCP 1515 reachable" || echo "WARN: TCP 1515 test failed"

echo
echo "=== 9. Summary ==="

cat <<SUMMARY
Forwarders configured:

External agents:
  Manager IP/host: 10.50.35.186
  Agent traffic:   10.50.35.186:1514/tcp
  Enrollment:      10.50.35.186:1515/tcp

Network devices syslog:
  Syslog server:   10.50.35.186
  Protocol:        UDP
  Port:            514

After adding a source:
  1. Check Wazuh Dashboard at http://10.50.35.186:5601/
  2. Check CyberSOC Command Center at http://10.50.35.186:8088/
  3. Refresh Mission Control.
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
