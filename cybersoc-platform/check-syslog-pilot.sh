#!/usr/bin/env bash
set -e

DURATION="${1:-30}"

echo "============================================================"
echo "CyberSOC Syslog Pilot Check"
echo "============================================================"

echo
echo "=== Backend/container port status ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep backend || true

echo
echo "=== Host listeners on 5514 ==="
sudo ss -lntup | grep 5514 || true

echo
echo "=== Last 5 minutes backend logs mentioning syslog/5514 ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  logs --since=5m backend | grep -Ei 'syslog|5514|udp|tcp|ingest|event|error|failed' || true

echo
echo "=== Packet capture on port 5514 for ${DURATION} seconds ==="
echo "Press Ctrl+C if you want to stop earlier."
sudo timeout "$DURATION" tcpdump -ni any port 5514 || true

echo
echo "Syslog pilot packet check completed."
