#!/usr/bin/env bash
set -e

ITEM_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
NOTE="${4:-Updated by rollout-action.sh}"

if [ -z "$ITEM_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./rollout-action.sh ITEM-ID start|hold|accept|complete|fail actor note"
  exit 1
fi

case "$ACTION" in
  start)
    ONBOARDING_STATUS="in_progress"
    VALIDATION_STATUS="pending"
    ACCEPTANCE_STATUS="pending"
    EXTRA_SQL=""
    ;;
  hold)
    ONBOARDING_STATUS="on_hold"
    VALIDATION_STATUS="pending"
    ACCEPTANCE_STATUS="pending"
    EXTRA_SQL=""
    ;;
  accept)
    ONBOARDING_STATUS="onboarded"
    VALIDATION_STATUS="validated"
    ACCEPTANCE_STATUS="accepted"
    EXTRA_SQL=""
    ;;
  complete)
    ONBOARDING_STATUS="completed"
    VALIDATION_STATUS="validated"
    ACCEPTANCE_STATUS="accepted"
    EXTRA_SQL="completed_at = now(),"
    ;;
  fail)
    ONBOARDING_STATUS="failed"
    VALIDATION_STATUS="failed"
    ACCEPTANCE_STATUS="rejected"
    EXTRA_SQL=""
    ;;
  *)
    echo "Invalid action. Use start, hold, accept, complete, or fail."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_ITEM_ID=$(sql_escape "$ITEM_ID")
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
update soc_rollout_items
set
  onboarding_status = '$ONBOARDING_STATUS',
  validation_status = '$VALIDATION_STATUS',
  acceptance_status = '$ACCEPTANCE_STATUS',
  $EXTRA_SQL
  notes = coalesce(notes,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_ITEM_ID';

select
  id,
  wave_id,
  item_name,
  item_type,
  source_ip,
  hostname,
  onboarding_status,
  validation_status,
  acceptance_status,
  completed_at,
  notes
from soc_rollout_items
where id = '$SAFE_ITEM_ID';
SQL

./sync-rollout-log-sources.sh >/dev/null 2>&1 || true
