#!/usr/bin/env bash
set -euo pipefail
cd /home/sajjad/cybersoc-platform

echo "Rolling back from backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943"
docker rm -f "cybersoc-command-center-api" "cybersoc-siem-soar-wazuh-ui" 2>/dev/null || true

if [ -d "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/cybersoc-command-center-api.bak" ]; then rm -rf "cybersoc-command-center-api"; cp -a "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/cybersoc-command-center-api.bak" "cybersoc-command-center-api"; fi
if [ -d "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/siem-soar-wazuh-ui.bak" ]; then rm -rf "siem-soar-wazuh-ui"; cp -a "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/siem-soar-wazuh-ui.bak" "siem-soar-wazuh-ui"; fi
if [ -d "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/cybersoc-command-center-data.bak" ]; then rm -rf "cybersoc-command-center-data"; cp -a "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/cybersoc-command-center-data.bak" "cybersoc-command-center-data"; fi
if [ -f "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/docker-compose.cybersoc-command-center.yml.bak" ]; then cp "backups/cybersoc-8088-wazuh-modules-ui-2026-06-04-110943/docker-compose.cybersoc-command-center.yml.bak" "docker-compose.cybersoc-command-center.yml"; fi

echo "Rollback files restored. Start previous compose if needed."
