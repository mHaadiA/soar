#!/usr/bin/env bash
set -e

CANDIDATE_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
NOTE="${4:-No note provided}"

if [ -z "$CANDIDATE_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./tuning-action.sh TUNE-ID approve|reject|defer|suppress-disabled|suppress-enabled actor note"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  approve) STATUS="approved" ;;
  reject) STATUS="rejected" ;;
  defer) STATUS="deferred" ;;
  suppress-disabled) STATUS="approved" ;;
  suppress-enabled) STATUS="approved" ;;
  *)
    echo "Invalid action."
    exit 1
    ;;
esac

ENABLE_SUPPRESSION="false"
if [ "$ACTION" = "suppress-enabled" ]; then
  ENABLE_SUPPRESSION="true"
fi

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_alert_tuning_candidates
set
  status = '$STATUS',
  reviewed_by = '$ACTOR',
  reviewed_at = now(),
  updated_at = now()
where id = '$CANDIDATE_ID';

insert into soc_tuning_audit_log (
  id,
  entity_type,
  entity_id,
  action,
  actor,
  details
)
values (
  'AUD-TUNE-' || md5('$CANDIDATE_ID-$ACTION-' || now()::text),
  'tuning_candidate',
  '$CANDIDATE_ID',
  '$ACTION',
  '$ACTOR',
  '$NOTE'
);

insert into soc_alert_suppression_rules (
  id,
  rule_id,
  alert_title,
  source,
  severity,
  suppression_type,
  suppression_minutes,
  reason,
  enabled,
  approved_by,
  approved_at,
  expiry_at,
  created_at,
  updated_at
)
select
  'SUPPRESS-' || md5(id),
  rule_id,
  alert_title,
  source,
  severity,
  candidate_type,
  coalesce(proposed_suppression_minutes, 60),
  '$NOTE',
  $ENABLE_SUPPRESSION,
  '$ACTOR',
  now(),
  now() + interval '7 days',
  now(),
  now()
from soc_alert_tuning_candidates
where id = '$CANDIDATE_ID'
  and '$ACTION' in ('suppress-disabled','suppress-enabled')
on conflict (id) do update set
  suppression_minutes = excluded.suppression_minutes,
  reason = excluded.reason,
  enabled = excluded.enabled,
  approved_by = excluded.approved_by,
  approved_at = excluded.approved_at,
  expiry_at = excluded.expiry_at,
  updated_at = now();

select
  id,
  rule_id,
  alert_title,
  severity,
  source,
  candidate_type,
  status,
  reviewed_by,
  reviewed_at
from soc_alert_tuning_candidates
where id = '$CANDIDATE_ID';

select
  id,
  rule_id,
  alert_title,
  source,
  severity,
  suppression_type,
  suppression_minutes,
  enabled,
  expiry_at
from soc_alert_suppression_rules
where id = 'SUPPRESS-' || md5('$CANDIDATE_ID');
SQL
