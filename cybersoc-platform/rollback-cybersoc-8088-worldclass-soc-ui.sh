#!/bin/bash
# Rollback script for CyberSOC 8088 redesign

LATEST_BACKUP=$(ls -td backups/cybersoc-8088-worldclass-ui-full-* 2>/dev/null | head -n 1)

if [ -z "$LATEST_BACKUP" ]; then
    # Fallback to general manual backup
    LATEST_BACKUP=$(ls -td backups/cybersoc-8088-worldclass-ui-manual* 2>/dev/null | head -n 1)
fi

if [ -z "$LATEST_BACKUP" ]; then
    echo "No backup found. Manual recovery required."
    exit 1
fi

echo "Rolling back to $LATEST_BACKUP..."
cp -v "$LATEST_BACKUP/server.js" cybersoc-command-center-api/server.js
cp -v "$LATEST_BACKUP/index.html" siem-soar-wazuh-ui/index.html
cp -v "$LATEST_BACKUP/app.js" siem-soar-wazuh-ui/app.js
cp -v "$LATEST_BACKUP/style.css" siem-soar-wazuh-ui/style.css

# Restart services
if command -v docker &> /dev/null; then
    docker compose -f docker-compose.cybersoc-command-center.yml restart cybersoc-command-center-api siem-soar-wazuh-ui
else
    echo "Warning: docker command not found. Please restart containers manually."
fi

echo "Rollback complete."
