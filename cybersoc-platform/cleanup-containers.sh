#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Stopping all running containers..."
docker compose -f docker-compose.production.yml down --remove-orphans

echo "Checking for any remaining containers using our ports..."
docker ps -a --filter "name=cybersoc" --filter "name=projectbolt" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "Stopping any remaining containers..."
cybersoc_ids="$(docker ps -aq --filter "name=cybersoc" || true)"
projectbolt_ids="$(docker ps -aq --filter "name=projectbolt" || true)"

if [ -n "$cybersoc_ids" ]; then
  docker stop $cybersoc_ids >/dev/null 2>&1 || true
fi

if [ -n "$projectbolt_ids" ]; then
  docker stop $projectbolt_ids >/dev/null 2>&1 || true
fi

echo "Removing stopped containers..."
if [ -n "$cybersoc_ids" ]; then
  docker rm $cybersoc_ids >/dev/null 2>&1 || true
fi

if [ -n "$projectbolt_ids" ]; then
  docker rm $projectbolt_ids >/dev/null 2>&1 || true
fi

echo "Checking ports..."
netstat -tulpn | grep -E ':(80|443|3000|3001|6379|9200|9201|5601|8443|9000|9001|1514|1515|514|55000)' || echo "All ports are free"

echo "Cleanup complete. Ready to deploy."
