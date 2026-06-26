#!/usr/bin/env bash
set -e

ACTION_ID="$1"
ACTION="$2"
ACTOR="${3:-Platform Team}"
NOTE="${4:-Updated by performance-action.sh}"

if [ -z "$ACTION_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./performance-action.sh ACTION-ID close|accept|reopen actor note"
  exit 1
fi

case "$ACTION" in
  close) STATUS="closed" ;;
  accept) STATUS="accepted" ;;
  reopen) STATUS="open" ;;
  *)
    echo "Invalid action. Use close, accept, or reopen."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_ACTION_ID=$(sql_escape "$ACTION_ID")
SAFE_ACTOR=$(sql_escape "$ACTOR")
SAFE_NOTE=$(sql_escape "$NOTE")

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
update soc_performance_actions
set
  action_status = '$STATUS',
  evidence = coalesce(evidence,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_ACTION_ID';

select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  evidence
from soc_performance_actions
where id = '$SAFE_ACTION_ID';
SQL
