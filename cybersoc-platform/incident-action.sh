#!/usr/bin/env bash
set -e

INCIDENT_NUMBER="$1"
ACTION="$2"
ACTOR="${3:-soc-analyst}"
NOTE="${4:-No note provided}"

if [ -z "$INCIDENT_NUMBER" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./incident-action.sh INCIDENT_NUMBER acknowledge|contain|resolve|close actor note"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
with target as (
  select id from incidents where incident_number = '$INCIDENT_NUMBER' limit 1
),
updated as (
  update incidents
  set
    status = case
      when '$ACTION' = 'acknowledge' then 'in_progress'
      when '$ACTION' = 'contain' then 'contained'
      when '$ACTION' = 'resolve' then 'resolved'
      when '$ACTION' = 'close' then 'closed'
      else status
    end,
    first_response_at = case
      when '$ACTION' = 'acknowledge' and first_response_at is null then now()
      else first_response_at
    end,
    containment_at = case
      when '$ACTION' = 'contain' and containment_at is null then now()
      else containment_at
    end,
    resolved_at = case
      when '$ACTION' in ('resolve','close') and resolved_at is null then now()
      else resolved_at
    end,
    closure_summary = case
      when '$ACTION' in ('resolve','close') then '$NOTE'
      else closure_summary
    end
  where id in (select id from target)
  returning id, incident_number, status
)
insert into incident_activity_log (
  id,
  incident_id,
  activity_type,
  activity_text,
  actor
)
select
  'ACT-' || md5(id || '-$ACTION-' || now()::text),
  id,
  '$ACTION',
  '$NOTE',
  '$ACTOR'
from updated;

select incident_number, title, priority, severity, status, assigned_to, sla_due_at
from incidents
where incident_number = '$INCIDENT_NUMBER';
SQL
