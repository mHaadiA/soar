#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
insert into soc_analyst_tasks (
  id,
  task_type,
  related_incident,
  title,
  priority,
  assigned_to,
  status,
  due_at,
  notes
)
select
  'TASK-' || md5(i.id || '-triage'),
  'incident_triage',
  i.incident_number,
  'Triage incident: ' || i.title,
  i.priority,
  coalesce(i.assigned_to, 'SOC Tier-1'),
  'open',
  case
    when i.priority = 'P1' then now() + interval '30 minutes'
    when i.priority = 'P2' then now() + interval '2 hours'
    else now() + interval '8 hours'
  end,
  'Auto-created from open incident ' || i.incident_number
from incidents i
where i.status = 'open'
  and i.priority in ('P1','P2','P3')
  and not exists (
    select 1
    from soc_analyst_tasks t
    where t.related_incident = i.incident_number
      and t.task_type = 'incident_triage'
      and t.status not in ('done','closed','cancelled')
  )
limit 100
on conflict (id) do nothing;

select priority, assigned_to, status, count(*)
from soc_analyst_tasks
group by priority, assigned_to, status
order by priority, assigned_to, status;
SQL
