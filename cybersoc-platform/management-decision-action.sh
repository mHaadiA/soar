#!/usr/bin/env bash
set -e

DECISION_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
NOTE="${4:-Updated by management-decision-action.sh}"

if [ -z "$DECISION_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./management-decision-action.sh DECISION-ID close|defer|reopen actor note"
  exit 1
fi

case "$ACTION" in
  close) STATUS="closed" ;;
  defer) STATUS="deferred" ;;
  reopen) STATUS="open" ;;
  *)
    echo "Invalid action. Use close, defer, or reopen."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_DECISION_ID=$(sql_escape "$DECISION_ID")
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
update soc_management_decisions
set
  decision_status = '$STATUS',
  evidence = coalesce(evidence,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_DECISION_ID';

select
  id,
  decision_area,
  decision_title,
  decision_status,
  decision_owner,
  target_date,
  evidence
from soc_management_decisions
where id = '$SAFE_DECISION_ID';
SQL
