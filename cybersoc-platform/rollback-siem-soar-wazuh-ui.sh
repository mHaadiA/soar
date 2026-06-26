#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

docker rm -f cybersoc-siem-soar-wazuh-ui 2>/dev/null || true

echo "Rolled back CyberSOC Wazuh SIEM/SOAR UI container."
echo "Existing CyberSOC UI was not modified."
