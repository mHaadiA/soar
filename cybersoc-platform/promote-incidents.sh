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
with candidate_alerts as (
  select
    a.id as alert_id,
    a.title,
    a.severity,
    a.status,
    a.source,
    a.created_at,
    a.description,
    a.rule_id,
    a.mitre_tactic,
    a.mitre_technique,
    case
      when a.severity = 'critical' then 'P1'
      when a.severity = 'high' then 'P2'
      when a.severity = 'medium' then 'P3'
      else 'P4'
    end as priority,
    case
      when a.rule_id = 'DET-003' then 'PB-001'
      when a.rule_id = 'DET-002' then 'PB-002'
      when a.rule_id = 'DET-005' then 'PB-003'
      when a.rule_id = 'DET-004' then 'PB-004'
      else null
    end as playbook_id
  from alerts a
  where a.status = 'open'
    and a.severity in ('critical','high','medium')
    and not exists (
      select 1 from incidents i where i.alert_id = a.id
    )
  order by
    case
      when a.severity = 'critical' then 1
      when a.severity = 'high' then 2
      when a.severity = 'medium' then 3
      else 4
    end,
    a.created_at desc
  limit 100
),
inserted as (
  insert into incidents (
    id,
    title,
    description,
    severity,
    status,
    created_at,
    alert_id,
    rule_id,
    playbook_id,
    incident_number,
    priority,
    category,
    assigned_to,
    escalation_level,
    sla_due_at,
    created_from
  )
  select
    'INC-' || md5(alert_id),
    title,
    left(description, 2000),
    severity,
    'open',
    now(),
    alert_id,
    rule_id,
    playbook_id,
    'INC-' || to_char(now(), 'YYYYMMDD') || '-' || upper(substr(md5(alert_id), 1, 6)),
    priority,
    'security',
    case
      when severity = 'critical' then 'SOC Tier-2'
      when severity = 'high' then 'SOC Tier-2'
      else 'SOC Tier-1'
    end,
    1,
    case
      when severity = 'critical' then now() + interval '1 hour'
      when severity = 'high' then now() + interval '4 hours'
      when severity = 'medium' then now() + interval '8 hours'
      else now() + interval '24 hours'
    end,
    'alert_promotion'
  from candidate_alerts
  on conflict (id) do nothing
  returning id, alert_id, title, severity, priority, playbook_id
)
insert into incident_activity_log (
  id,
  incident_id,
  activity_type,
  activity_text,
  actor
)
select
  'ACT-' || md5(id || '-created'),
  id,
  'created',
  'Incident created automatically from alert ' || alert_id || '. Assigned priority ' || priority || '.',
  'system'
from inserted
on conflict (id) do nothing;

select count(*) as total_incidents from incidents;

select
  priority,
  severity,
  status,
  count(*) as total
from incidents
group by priority, severity, status
order by priority, severity, status;
SQL
