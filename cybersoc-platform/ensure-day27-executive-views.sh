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
create or replace view vw_executive_review_latest as
select *
from soc_executive_review_cycles
order by period_end desc, created_at desc
limit 1;

create or replace view vw_executive_scorecard_latest as
select s.*
from soc_executive_scorecards s
join (
  select id
  from soc_executive_review_cycles
  order by period_end desc, created_at desc
  limit 1
) r on r.id = s.review_cycle_id
order by s.scorecard_area, s.metric_name;

create or replace view vw_sla_scorecard_latest as
select s.*
from soc_sla_scorecards s
join (
  select id
  from soc_executive_review_cycles
  order by period_end desc, created_at desc
  limit 1
) r on r.id = s.review_cycle_id
order by
  case risk_status when 'attention' then 1 when 'watch' then 2 else 3 end,
  sla_area;

create or replace view vw_management_decision_queue as
select
  id,
  review_cycle_id,
  decision_area,
  decision_title,
  decision_detail,
  decision_status,
  decision_owner,
  target_date,
  case
    when decision_status in ('closed','completed') then 'closed'
    when target_date < current_date then 'overdue'
    when target_date <= current_date + 7 then 'due_soon'
    else 'within_plan'
  end as timeline_status,
  evidence,
  updated_at
from soc_management_decisions
order by
  case
    when decision_status = 'open' and target_date < current_date then 1
    when decision_status = 'open' then 2
    when decision_status = 'deferred' then 3
    else 4
  end,
  target_date;

create or replace view vw_management_followup_queue as
select
  id,
  decision_id,
  followup_title,
  owner_name,
  priority,
  due_date,
  followup_status,
  case
    when followup_status in ('closed','completed') then 'closed'
    when due_date < current_date then 'overdue'
    when due_date <= current_date + 7 then 'due_soon'
    else 'within_plan'
  end as timeline_status,
  progress_notes,
  updated_at
from soc_management_followups
order by
  case priority when 'high' then 1 when 'medium' then 2 else 3 end,
  due_date;

create or replace view vw_executive_report_register_latest as
select
  id,
  review_cycle_id,
  report_title,
  report_type,
  report_file,
  report_status,
  prepared_by,
  reviewed_by,
  reviewed_at,
  approved_by,
  approved_at,
  notes,
  created_at,
  updated_at
from soc_executive_report_register
order by created_at desc;

create or replace view vw_day27_executive_pack_score as
select
  (select count(*) from soc_executive_review_cycles) as review_cycles,
  (select count(*) from soc_executive_scorecards) as scorecard_items,
  (select count(*) from soc_executive_scorecards where score_status = 'attention') as scorecard_attention_items,
  (select count(*) from soc_sla_scorecards) as sla_scorecards,
  (select count(*) from soc_sla_scorecards where risk_status = 'attention') as sla_attention_items,
  (select count(*) from soc_management_decisions where decision_status = 'open') as open_management_decisions,
  (select count(*) from soc_management_followups where followup_status = 'open') as open_followups,
  (select count(*) from soc_executive_report_register) as executive_reports;

select * from vw_day27_executive_pack_score;
SQL
