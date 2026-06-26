# Linux Wazuh Agent Onboarding

## Target

CyberSOC / Wazuh Manager IP: `10.50.35.186`

## Required network access

- Agent to manager: TCP/1514
- Enrollment: TCP/1515

## Ubuntu / Debian agent installation

```bash
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | sudo gpg --dearmor -o /usr/share/keyrings/wazuh.gpg

echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" | \
sudo tee /etc/apt/sources.list.d/wazuh.list

sudo apt update

sudo WAZUH_MANAGER="10.50.35.186" apt install wazuh-agent -y

sudo systemctl daemon-reload
sudo systemctl enable wazuh-agent
sudo systemctl start wazuh-agent

sudo systemctl status wazuh-agent
```

## Linux endpoint validation

```bash
sudo systemctl status wazuh-agent
sudo tail -f /var/ossec/logs/ossec.log
```

## Logs to validate

- `/var/log/auth.log`
- `/var/log/syslog`
- SSH login failures
- sudo activity
- auditd logs, if enabled

## CyberSOC server validation

```bash
docker ps | grep wazuh-manager
docker logs --tail=100 cybersoc-wazuh-manager-1
sudo tcpdump -ni any port 1514 or port 1515
```

