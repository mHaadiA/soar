#!/usr/bin/env bash
set -e

sudo apt update
sudo apt install -y socat

sudo tee /etc/systemd/system/wazuh-agent-1514-proxy.service >/dev/null <<'SERVICE'
[Unit]
Description=Wazuh Agent 1514 TCP Proxy
After=network.target docker.service

[Service]
ExecStart=/usr/bin/socat TCP-LISTEN:1514,fork,reuseaddr TCP:127.0.0.1:1514
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SERVICE

sudo tee /etc/systemd/system/wazuh-enrollment-1515-proxy.service >/dev/null <<'SERVICE'
[Unit]
Description=Wazuh Enrollment 1515 TCP Proxy
After=network.target docker.service

[Service]
ExecStart=/usr/bin/socat TCP-LISTEN:1515,fork,reuseaddr TCP:127.0.0.1:1515
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SERVICE

sudo systemctl daemon-reload
sudo systemctl enable --now wazuh-agent-1514-proxy.service
sudo systemctl enable --now wazuh-enrollment-1515-proxy.service

sudo ufw allow 1514/tcp || true
sudo ufw allow 1515/tcp || true

echo
echo "=== Wazuh pilot listeners ==="
sudo ss -lntp | grep -E ':1514|:1515|:55000' || true

echo
echo "Wazuh pilot ports enabled."
