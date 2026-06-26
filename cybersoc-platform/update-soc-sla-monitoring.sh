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
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
delete from soc_sla_monitoring
where created_at < now() - interval '30 days';

insert into soc_sla_monitoring (
  id,
  sla_area,
  item_id,
  item_title,
  priority,
  severity,
  owner_name,
  due_at,
  current_status,
  sla_status,
  escalation_required,
  evidence,
  created_at,
  updated_at
)
select
  'SLA-INC-' || id,
  'incident',
  id,
  title,
  priority,
  severity,
  owner,
  sla_due_at,
  status,
  case
    when status in ('closed','resolved') then 'closed'
    when sla_due_at < now() then 'breached'
    when sla_due_at < now() + interval '2 hours' then 'due_soon'
    else 'within_sla'
  end,
  case
    when status not in ('closed','resolved') and sla_due_at < now() then true
    else false
  end,
  'Incident SLA monitoring',
  now(),
  now()
from incidents
where status not in ('closed','resolved')
on conflict (id) do update set
  item_title = excluded.item_title,
  priority = excluded.priority,
  severity = excluded.severity,
  owner_name = excluded.owner_name,
  due_at = excluded.due_at,
  current_status = excluded.current_status,
  sla_status = excluded.sla_status,
  escalation_required = excluded.escalation_required,
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_sla_monitoring (
  id,
  sla_area,
  item_id,
  item_title,
  priority,
  severity,
  owner_name,
  due_date,
  current_status,
  sla_status,
  escalation_required,
  evidence,
  created_at,
  updated_at
)
select
  'SLA-VULN-' || t.id,
  'vulnerability_remediation',
  t.id,
  t.task_title,
  t.priority,
  v.severity,
  t.owner_name,
  t.due_date,
  t.status,
  case
    when t.status in ('closed','cancelled','accepted_risk') then 'closed'
    when t.due_date < current_date then 'breached'
    when t.due_date <= current_date + 3 then 'due_soon'
    else 'within_sla'
  end,
  case
    when t.status not in ('closed','cancelled','accepted_risk') and t.due_date < current_date then true
    else false
  end,
  'Vulnerability remediation SLA monitoring',
  now(),
  now()
from soc_remediation_tasks t
left join soc_vulnerability_findings v on v.id = t.vulnerability_id
where t.status not in ('closed','cancelled','accepted_risk')
on conflict (id) do update set
  item_title = excluded.item_title,
  priority = excluded.priority,
  severity = excluded.severity,
  owner_name = excluded.owner_name,
  due_date = excluded.due_date,
  current_status = excluded.current_status,
  sla_status = excluded.sla_status,
  escalation_required = excluded.escalation_required,
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_sla_monitoring (
  id,
  sla_area,
  item_id,
  item_title,
  priority,
  severity,
  owner_name,
  due_date,
  current_status,
  sla_status,
  escalation_required,
  evidence,
  created_at,
  updated_at
)
select
  'SLA-TUNE-' || id,
  'alert_tuning',
  id,
  alert_title,
  case
    when severity = 'critical' then 'P1'
    when severity = 'high' then 'P2'
    else 'P3'
  end,
  severity,
  reviewed_by,
  created_at::date + 3,
  status,
  case
    when status in ('approved','rejected') then 'closed'
    when created_at::date + 3 < current_date then 'breached'
    when created_at::date + 3 <= current_date + 1 then 'due_soon'
    else 'within_sla'
  end,
  case
    when status = 'pending_review' and created_at::date + 3 < current_date then true
    else false
  end,
  'Alert tuning review SLA monitoring',
  now(),
  now()
from soc_alert_tuning_candidates
where status in ('pending_review','deferred')
on conflict (id) do update set
  item_title = excluded.item_title,
  priority = excluded.priority,
  severity = excluded.severity,
  owner_name = excluded.owner_name,
  due_date = excluded.due_date,
  current_status = excluded.current_status,
  sla_status = excluded.sla_status,
  escalation_required = excluded.escalation_required,
  evidence = excluded.evidence,
  updated_at = now();

select
  sla_area,
  sla_status,
  escalation_required,
  count(*) as items
from soc_sla_monitoring
group by sla_area, sla_status, escalation_required
order by sla_area, sla_status;
SQL
