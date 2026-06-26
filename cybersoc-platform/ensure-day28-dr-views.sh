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
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
create or replace view vw_dr_latest_drill as
select *
from soc_dr_drills
order by started_at desc nulls last, created_at desc
limit 1;

create or replace view vw_backup_restore_latest as
select *
from soc_backup_restore_tests
order by created_at desc
limit 1;

create or replace view vw_dr_drill_history as
select
  d.id,
  d.drill_name,
  d.drill_type,
  d.started_at,
  d.completed_at,
  d.rto_target_minutes,
  d.rpo_target_minutes,
  d.measured_rto_minutes,
  d.measured_rpo_minutes,
  d.result_status,
  d.evidence_file,
  b.backup_file,
  b.backup_size_bytes,
  b.checksum_status,
  b.restore_status,
  b.validation_status,
  b.restore_duration_seconds
from soc_dr_drills d
left join soc_backup_restore_tests b on b.drill_id = d.id
order by d.started_at desc nulls last, d.created_at desc;

create or replace view vw_dr_resilience_latest as
select *
from soc_dr_resilience_scorecards
order by scorecard_date desc, created_at desc
limit 1;

create or replace view vw_dr_evidence_latest as
select
  id,
  drill_id,
  evidence_type,
  evidence_file,
  evidence_summary,
  collected_by,
  collected_at
from soc_dr_evidence
order by collected_at desc;

create or replace view vw_dr_action_queue as
select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  recommendation,
  evidence,
  target_date,
  case
    when action_status in ('closed','accepted') then 'closed'
    when target_date < current_date then 'overdue'
    when target_date <= current_date + 7 then 'due_soon'
    else 'within_plan'
  end as timeline_status,
  updated_at
from soc_dr_actions
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;

create or replace view vw_day28_dr_resilience_score as
select
  (select count(*) from soc_dr_drills) as total_drills,
  (select count(*) from soc_dr_drills where result_status = 'passed') as passed_drills,
  (select count(*) from soc_dr_drills where result_status = 'failed') as failed_drills,
  (select backup_available from vw_dr_resilience_latest) as backup_available,
  (select backup_verified from vw_dr_resilience_latest) as backup_verified,
  (select restore_tested from vw_dr_resilience_latest) as restore_tested,
  (select rto_met from vw_dr_resilience_latest) as rto_met,
  (select rpo_met from vw_dr_resilience_latest) as rpo_met,
  (select resilience_score from vw_dr_resilience_latest) as resilience_score,
  (select risk_status from vw_dr_resilience_latest) as risk_status,
  (select count(*) from soc_dr_actions where action_status = 'open') as open_dr_actions;

select * from vw_day28_dr_resilience_score;
SQL
