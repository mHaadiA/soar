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
echo "Ensure Day 26 Compliance Views"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
create or replace view vw_day26_compliance_score as
select
  (select count(*) from soc_compliance_controls) as total_controls,
  (select count(*) from soc_compliance_controls where implementation_status = 'implemented') as implemented_controls,
  (select count(*) from soc_compliance_controls where implementation_status = 'partial') as partial_controls,
  (select count(*) from soc_compliance_gaps where gap_status = 'open') as open_compliance_gaps,
  (select count(*) from soc_compliance_evidence_runs where run_status = 'completed') as completed_evidence_runs,
  (select count(*) from soc_compliance_evidence_items where evidence_status = 'collected') as collected_evidence_items,
  (select count(*) from soc_regulator_reports where report_status in ('draft','reviewed','approved')) as regulator_reports,
  round(
    (
      (select count(*) from soc_compliance_controls where implementation_status = 'implemented')::numeric
      / nullif((select count(*) from soc_compliance_controls), 0)
    ) * 100,
    2
  ) as compliance_implementation_percent;

create or replace view vw_compliance_control_detail_day26 as
select
  c.id,
  f.framework_name,
  c.control_id,
  c.control_title,
  c.control_domain,
  c.control_objective,
  c.implementation_status,
  c.responsible_team,
  c.evidence_frequency,
  c.risk_level,
  count(g.id) filter (where g.gap_status = 'open') as open_gaps,
  c.updated_at
from soc_compliance_controls c
join soc_compliance_frameworks f on f.id = c.framework_id
left join soc_compliance_gaps g on g.control_ref = c.control_id
group by
  c.id,
  f.framework_name,
  c.control_id,
  c.control_title,
  c.control_domain,
  c.control_objective,
  c.implementation_status,
  c.responsible_team,
  c.evidence_frequency,
  c.risk_level,
  c.updated_at
order by c.control_id;

create or replace view vw_compliance_evidence_latest_runs as
select
  id,
  run_started_at,
  run_completed_at,
  run_status,
  total_evidence_items,
  collected_items,
  failed_items,
  output_dir,
  notes
from soc_compliance_evidence_runs
order by run_started_at desc
limit 20;

create or replace view vw_compliance_evidence_items_latest as
select i.*
from soc_compliance_evidence_items i
join (
  select id
  from soc_compliance_evidence_runs
  order by run_started_at desc
  limit 1
) r on r.id = i.run_id
order by i.evidence_title;

create or replace view vw_compliance_gap_queue as
select
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  case
    when gap_status in ('closed','accepted') then 'closed'
    when target_date < current_date then 'overdue'
    when target_date <= current_date + 7 then 'due_soon'
    else 'within_plan'
  end as timeline_status,
  evidence,
  updated_at
from soc_compliance_gaps
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;

create or replace view vw_regulator_report_queue as
select
  id,
  report_title,
  report_type,
  report_period_start,
  report_period_end,
  report_file,
  report_status,
  prepared_by,
  reviewed_by,
  reviewed_at,
  approved_by,
  approved_at,
  notes,
  updated_at
from soc_regulator_reports
order by created_at desc;

select 'Day 26 compliance views created successfully' as status;
SQL

echo
echo "=== Verify Day 26 views ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_day26_compliance_score',
    'vw_compliance_control_detail_day26',
    'vw_compliance_gap_queue',
    'vw_compliance_evidence_latest_runs',
    'vw_compliance_evidence_items_latest',
    'vw_regulator_report_queue'
  )
order by table_name;

select * from vw_day26_compliance_score;

select
  id,
  control_ref,
  gap_title,
  severity,
  owner_team,
  gap_status,
  target_date,
  timeline_status
from vw_compliance_gap_queue
limit 20;

select
  id,
  run_status,
  total_evidence_items,
  collected_items,
  failed_items,
  output_dir
from vw_compliance_evidence_latest_runs
limit 5;

select
  id,
  report_title,
  report_status,
  report_file
from vw_regulator_report_queue
limit 5;
SQL

echo
echo "Day 26 compliance views are ready."
