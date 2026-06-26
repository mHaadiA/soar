#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== MISP Logs ==="
docker compose -f docker-compose.production.yml logs --tail 50 misp 2>&1 | tail -30

echo -e "\n=== Backend Logs ==="
docker compose -f docker-compose.production.yml logs --tail 50 backend 2>&1 | tail -30

echo -e "\n=== Wazuh Manager Logs ==="
docker compose -f docker-compose.production.yml logs --tail 50 wazuh-manager 2>&1 | tail -30
