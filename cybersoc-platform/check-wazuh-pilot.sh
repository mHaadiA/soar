#!/usr/bin/env bash
set -e

echo "============================================================"
echo "CyberSOC Wazuh Pilot Check"
echo "============================================================"

echo
echo "=== Wazuh containers ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep wazuh || true

echo
echo "=== Wazuh ports ==="
sudo ss -lntup | grep -E ':1514|:1515|:55000' || true

echo
echo "=== Wazuh manager recent logs ==="
docker logs --tail=120 cybersoc-wazuh-manager-1 2>/dev/null || true

echo
echo "=== Wazuh agents, if agent_control exists ==="
docker exec cybersoc-wazuh-manager-1 sh -lc '/var/ossec/bin/agent_control -l 2>/dev/null || /var/ossec/bin/manage_agents -l 2>/dev/null || true'

echo
echo "=== Network packet capture hint ==="
echo "To watch enrollment/agent traffic:"
echo "sudo tcpdump -ni any port 1514 or port 1515"
