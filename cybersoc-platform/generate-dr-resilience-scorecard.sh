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
echo "CyberSOC DR Resilience Scorecard"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
insert into soc_dr_resilience_scorecards (
  id,
  scorecard_date,
  backup_available,
  backup_verified,
  restore_tested,
  rto_met,
  rpo_met,
  evidence_available,
  resilience_score,
  risk_status,
  summary,
  created_at,
  updated_at
)
select
  'DR-SCORE-' || to_char(current_date, 'YYYYMMDD'),
  current_date,
  exists (
    select 1 from soc_backup_restore_tests
    where backup_file is not null
  ),
  exists (
    select 1 from soc_backup_restore_tests
    where checksum_status in ('passed','not_available')
  ),
  exists (
    select 1 from soc_backup_restore_tests
    where restore_status = 'passed'
      and validation_status = 'passed'
  ),
  exists (
    select 1 from soc_dr_drills
    where result_status = 'passed'
      and measured_rto_minutes <= rto_target_minutes
  ),
  exists (
    select 1 from soc_dr_drills
    where result_status = 'passed'
      and measured_rpo_minutes <= rpo_target_minutes
  ),
  exists (
    select 1 from soc_dr_evidence
    where collected_at > now() - interval '30 days'
  ),
  round(
    (
      (case when exists (select 1 from soc_backup_restore_tests where backup_file is not null) then 1 else 0 end) +
      (case when exists (select 1 from soc_backup_restore_tests where checksum_status in ('passed','not_available')) then 1 else 0 end) +
      (case when exists (select 1 from soc_backup_restore_tests where restore_status = 'passed' and validation_status = 'passed') then 1 else 0 end) +
      (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rto_minutes <= rto_target_minutes) then 1 else 0 end) +
      (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rpo_minutes <= rpo_target_minutes) then 1 else 0 end) +
      (case when exists (select 1 from soc_dr_evidence where collected_at > now() - interval '30 days') then 1 else 0 end)
    )::numeric / 6 * 100,
    2
  ),
  case
    when (
      (
        (case when exists (select 1 from soc_backup_restore_tests where backup_file is not null) then 1 else 0 end) +
        (case when exists (select 1 from soc_backup_restore_tests where checksum_status in ('passed','not_available')) then 1 else 0 end) +
        (case when exists (select 1 from soc_backup_restore_tests where restore_status = 'passed' and validation_status = 'passed') then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rto_minutes <= rto_target_minutes) then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rpo_minutes <= rpo_target_minutes) then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_evidence where collected_at > now() - interval '30 days') then 1 else 0 end)
      )::numeric / 6 * 100
    ) >= 85 then 'normal'
    when (
      (
        (case when exists (select 1 from soc_backup_restore_tests where backup_file is not null) then 1 else 0 end) +
        (case when exists (select 1 from soc_backup_restore_tests where checksum_status in ('passed','not_available')) then 1 else 0 end) +
        (case when exists (select 1 from soc_backup_restore_tests where restore_status = 'passed' and validation_status = 'passed') then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rto_minutes <= rto_target_minutes) then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_drills where result_status = 'passed' and measured_rpo_minutes <= rpo_target_minutes) then 1 else 0 end) +
        (case when exists (select 1 from soc_dr_evidence where collected_at > now() - interval '30 days') then 1 else 0 end)
      )::numeric / 6 * 100
    ) >= 60 then 'watch'
    else 'attention'
  end,
  'DR resilience score generated from latest backup and restore drill evidence.',
  now(),
  now()
on conflict (id) do update set
  backup_available = excluded.backup_available,
  backup_verified = excluded.backup_verified,
  restore_tested = excluded.restore_tested,
  rto_met = excluded.rto_met,
  rpo_met = excluded.rpo_met,
  evidence_available = excluded.evidence_available,
  resilience_score = excluded.resilience_score,
  risk_status = excluded.risk_status,
  summary = excluded.summary,
  updated_at = now();

select *
from soc_dr_resilience_scorecards
order by scorecard_date desc
limit 10;
SQL
