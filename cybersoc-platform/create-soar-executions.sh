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
insert into soc_soar_executions (
  id,
  recommendation_id,
  action_id,
  execution_mode,
  target_control,
  indicator_type,
  indicator_value,
  approval_status,
  execution_status,
  requested_by,
  approved_by,
  approved_at,
  execution_notes
)
select
  'SOAR-EXEC-' || md5(r.id),
  r.id,
  case
    when r.recommendation_type = 'block_ip' then 'SOAR-ACT-001'
    when r.recommendation_type = 'block_domain' then 'SOAR-ACT-002'
    when r.recommendation_type = 'block_url' then 'SOAR-ACT-003'
    when r.recommendation_type = 'isolate_endpoint' then 'SOAR-ACT-004'
    when r.recommendation_type = 'disable_user' then 'SOAR-ACT-005'
    else null
  end,
  'export_only',
  r.target_control,
  r.indicator_type,
  r.indicator_value,
  'approved',
  'pending_export',
  r.created_by,
  r.reviewed_by,
  r.reviewed_at,
  'Approved SOAR recommendation converted to export-only execution.'
from soc_soar_recommendations r
where r.status = 'approved'
  and not exists (
    select 1 from soc_soar_executions e where e.recommendation_id = r.id
  )
on conflict (id) do nothing;

insert into soc_soar_audit_log (
  id,
  entity_type,
  entity_id,
  action,
  actor,
  details
)
select
  'AUD-' || md5(id || '-execution-created'),
  'execution',
  id,
  'created',
  'soar-engine',
  'Execution created in export-only mode.'
from soc_soar_executions
where created_at > now() - interval '5 minutes'
on conflict (id) do nothing;

select
  target_control,
  indicator_type,
  approval_status,
  execution_status,
  count(*) as executions
from soc_soar_executions
group by target_control, indicator_type, approval_status, execution_status
order by executions desc;
SQL
