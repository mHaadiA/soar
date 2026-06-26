#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1}"
LIMIT="${1:-${WAZUH_THREAT_EVENT_SYNC_LIMIT:-500}}"

curl -skS \
  -X POST \
  -H 'Content-Type: application/json' \
  --data "{\"limit\":${LIMIT}}" \
  "${BASE_URL}/api/soc/admin/sync-wazuh-threat-events?limit=${LIMIT}"
printf '\n'
