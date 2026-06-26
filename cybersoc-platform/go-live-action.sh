#!/usr/bin/env bash
set -e

ITEM_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
EVIDENCE="${4:-Updated via go-live-action.sh}"

if [ -z "$ITEM_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./go-live-action.sh GL-001 pass|fail|pending|signoff actor evidence"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  pass)
    SQL="current_status = 'pass', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  fail)
    SQL="current_status = 'fail', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  pending)
    SQL="current_status = 'pending', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  signoff)
    SQL="signed_off_by = '$ACTOR', signed_off_at = now(), evidence = coalesce(evidence,'') || E'\nSignoff: $EVIDENCE', updated_at = now()"
    ;;
  *)
    echo "Invalid action. Use pass, fail, pending, or signoff."
    exit 1
    ;;
esac

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_go_live_acceptance
set $SQL
where id = '$ITEM_ID';

select id, control_area, acceptance_item, current_status, signed_off_by, signed_off_at, evidence
from soc_go_live_acceptance
where id = '$ITEM_ID';
SQL
