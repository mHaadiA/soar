#!/usr/bin/env bash
set -e

PILOT_ID="$1"
ACTION="$2"
NOTE="${3:-Updated by SOC}"

if [ -z "$PILOT_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./pilot-action.sh PILOT-ID start|pass|fail|hold|complete note"
  exit 1
fi

case "$ACTION" in
  start) STATUS="in_progress"; EXTRA="started_at = coalesce(started_at, now())," ;;
  pass) STATUS="validated"; EXTRA="" ;;
  complete) STATUS="completed"; EXTRA="completed_at = now()," ;;
  fail) STATUS="failed"; EXTRA="" ;;
  hold) STATUS="on_hold"; EXTRA="" ;;
  *)
    echo "Invalid action. Use start, pass, fail, hold, complete."
    exit 1
    ;;
esac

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
update soc_pilot_onboarding
set
  pilot_status = '$STATUS',
  $EXTRA
  notes = coalesce(notes,'') || E'\n[$ACTION] $NOTE',
  updated_at = now()
where id = '$PILOT_ID';

select id, pilot_area, pilot_name, source_ip, pilot_status, started_at, completed_at, notes
from soc_pilot_onboarding
where id = '$PILOT_ID';
SQL
