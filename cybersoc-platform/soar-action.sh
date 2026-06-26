#!/usr/bin/env bash
set -e

REC_ID="$1"
ACTION="$2"
ACTOR="${3:-soc-manager}"
NOTE="${4:-No note provided}"

if [ -z "$REC_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./soar-action.sh RECOMMENDATION_ID approve|reject|defer actor note"
  exit 1
fi

case "$ACTION" in
  approve) STATUS="approved" ;;
  reject) STATUS="rejected" ;;
  defer) STATUS="deferred" ;;
  *) echo "Invalid action. Use approve, reject, or defer."; exit 1 ;;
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
update soc_soar_recommendations
set
  status = '$STATUS',
  reviewed_by = '$ACTOR',
  reviewed_at = now(),
  updated_at = now()
where id = '$REC_ID';

insert into soc_soar_audit_log (
  id,
  entity_type,
  entity_id,
  action,
  actor,
  details
)
values (
  'AUD-' || md5('$REC_ID-$ACTION-' || now()::text),
  'recommendation',
  '$REC_ID',
  '$ACTION',
  '$ACTOR',
  '$NOTE'
);

select
  id,
  recommendation_type,
  target_control,
  indicator_type,
  indicator_value,
  severity,
  confidence,
  status,
  reviewed_by,
  reviewed_at
from soc_soar_recommendations
where id = '$REC_ID';
SQL
