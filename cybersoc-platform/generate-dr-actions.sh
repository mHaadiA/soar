#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC DR Action Generator"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
insert into soc_dr_actions (
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  recommendation,
  evidence,
  target_date,
  created_at,
  updated_at
)
select
  'DR-ACTION-NO-BACKUP',
  'Backup',
  'No production backup evidence found',
  'high',
  'Platform Team',
  'open',
  'Run final production backup and verify generated files.',
  'No backup file found in soc_backup_restore_tests.',
  current_date + 3,
  now(),
  now()
where not exists (
  select 1 from soc_backup_restore_tests where backup_file is not null
)
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_dr_actions (
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  recommendation,
  evidence,
  target_date,
  created_at,
  updated_at
)
select
  'DR-ACTION-RESTORE-FAILED',
  'Restore Drill',
  'Latest restore drill failed',
  'high',
  'Platform Team',
  'open',
  'Review pg_restore output, backup format, database roles, and schema compatibility.',
  'Latest restore or validation status failed.',
  current_date + 7,
  now(),
  now()
where exists (
  select 1 from soc_backup_restore_tests
  where created_at = (select max(created_at) from soc_backup_restore_tests)
    and (restore_status <> 'passed' or validation_status <> 'passed')
)
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_dr_actions (
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  recommendation,
  evidence,
  target_date,
  created_at,
  updated_at
)
select
  'DR-ACTION-RTO-MISSED',
  'RTO',
  'Measured RTO exceeds target',
  'medium',
  'Platform Team / Management',
  'open',
  'Review restore performance, backup size, storage speed, and target RTO.',
  'Latest successful drill exceeded configured RTO target.',
  current_date + 14,
  now(),
  now()
where exists (
  select 1 from soc_dr_drills
  where completed_at = (select max(completed_at) from soc_dr_drills where result_status = 'passed')
    and measured_rto_minutes > rto_target_minutes
)
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_dr_actions (
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  recommendation,
  evidence,
  target_date,
  created_at,
  updated_at
)
select
  'DR-ACTION-RPO-MISSED',
  'RPO',
  'Measured RPO exceeds target',
  'medium',
  'Platform Team / Management',
  'open',
  'Increase backup frequency or review RPO target.',
  'Latest successful drill exceeded configured RPO target.',
  current_date + 14,
  now(),
  now()
where exists (
  select 1 from soc_dr_drills
  where completed_at = (select max(completed_at) from soc_dr_drills where result_status = 'passed')
    and measured_rpo_minutes > rpo_target_minutes
)
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

select id, action_area, action_title, severity, owner_team, action_status, target_date
from soc_dr_actions
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;
SQL
