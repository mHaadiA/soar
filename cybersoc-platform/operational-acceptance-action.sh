#!/usr/bin/env bash
set -e

ITEM_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
EVIDENCE="${4:-Updated by operational-acceptance-action.sh}"

if [ -z "$ITEM_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./operational-acceptance-action.sh OA-001 pass|fail|pending|signoff actor evidence"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  pass)
    SQL_SET="current_state = 'pass', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  fail)
    SQL_SET="current_state = 'fail', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  pending)
    SQL_SET="current_state = 'pending', evidence = '$EVIDENCE', updated_at = now()"
    ;;
  signoff)
    SQL_SET="signed_off_by = '$ACTOR', signed_off_at = now(), evidence = coalesce(evidence,'') || E'\nSignoff: $EVIDENCE', updated_at = now()"
    ;;
  *)
    echo "Invalid action."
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
update soc_operational_acceptance
set $SQL_SET
where id = '$ITEM_ID';

insert into soc_tuning_audit_log (
  id,
  entity_type,
  entity_id,
  action,
  actor,
  details
)
values (
  'AUD-OA-' || md5('$ITEM_ID-$ACTION-' || now()::text),
  'operational_acceptance',
  '$ITEM_ID',
  '$ACTION',
  '$ACTOR',
  '$EVIDENCE'
);

select id, acceptance_area, acceptance_item, current_state, signed_off_by, signed_off_at, evidence
from soc_operational_acceptance
where id = '$ITEM_ID';
SQL
