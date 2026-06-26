#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

echo "Rolling back CyberSOC command center deployment from backup:"
echo "backups/cybersoc-command-center-2026-06-03-123117"

docker rm -f "cybersoc-command-center-api" "cybersoc-siem-soar-wazuh-ui" 2>/dev/null || true

if [ -d "backups/cybersoc-command-center-2026-06-03-123117/cybersoc-command-center-api.bak" ]; then
  rm -rf "cybersoc-command-center-api"
  cp -a "backups/cybersoc-command-center-2026-06-03-123117/cybersoc-command-center-api.bak" "cybersoc-command-center-api"
fi

if [ -d "backups/cybersoc-command-center-2026-06-03-123117/siem-soar-wazuh-ui.bak" ]; then
  rm -rf "siem-soar-wazuh-ui"
  cp -a "backups/cybersoc-command-center-2026-06-03-123117/siem-soar-wazuh-ui.bak" "siem-soar-wazuh-ui"
fi

if [ -f "backups/cybersoc-command-center-2026-06-03-123117/docker-compose.cybersoc-command-center.yml.bak" ]; then
  cp "backups/cybersoc-command-center-2026-06-03-123117/docker-compose.cybersoc-command-center.yml.bak" "docker-compose.cybersoc-command-center.yml"
fi

echo "Rollback files restored. Re-run your previous UI compose if needed."
