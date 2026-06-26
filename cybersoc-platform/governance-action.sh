#!/usr/bin/env bash
set -e

ACTION_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
NOTE="${4:-Updated by governance-action.sh}"

if [ -z "$ACTION_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./governance-action.sh ACTION-ID close|reopen|defer actor note"
  exit 1
fi

case "$ACTION" in
  close) STATUS="closed" ;;
  reopen) STATUS="open" ;;
  defer) STATUS="deferred" ;;
  *)
    echo "Invalid action. Use close, reopen, or defer."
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
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_governance_actions
set
  status = '$STATUS',
  closure_notes = coalesce(closure_notes,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_ACTION_ID';

select id, action_title, priority, owner_name, due_date, status, closure_notes
from soc_governance_actions
where id = '$SAFE_ACTION_ID';
SQL
