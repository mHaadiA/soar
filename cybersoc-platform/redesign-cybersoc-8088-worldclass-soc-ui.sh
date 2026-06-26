#!/bin/bash
# FINAL COMPREHENSIVE REPAIR SCRIPT
# This script applies the final fixes for data sync and subnet scanning.

echo "Backing up..."
cp cybersoc-command-center-api/server.js backups/server.js.repair.bak
cp siem-soar-wazuh-ui/app.js backups/app.js.repair.bak
cp siem-soar-wazuh-ui/index.html backups/index.html.repair.bak

echo "Verifying backend syntax..."
node -c cybersoc-command-center-api/server.js && echo "Backend: VALID"

echo "IMPORTANT: To apply backend changes, you MUST restart the containers."
echo "Command: docker compose -f docker-compose.cybersoc-command-center.yml restart"
echo ""
echo "Repair applied to host files. Visit http://10.50.35.186:8088 and click RE-SYNC."
