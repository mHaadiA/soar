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
create or replace view vw_performance_latest_snapshot as
select *
from soc_performance_snapshots
order by snapshot_time desc
limit 1;

create or replace view vw_api_latency_latest as
select distinct on (endpoint)
  endpoint,
  measured_at,
  http_code,
  connect_ms,
  ttfb_ms,
  total_ms,
  response_bytes,
  latency_status,
  notes
from soc_api_latency_measurements
order by endpoint, measured_at desc;

create or replace view vw_api_latency_summary as
select
  endpoint,
  count(*) as measurements,
  round(avg(total_ms)::numeric, 2) as avg_total_ms,
  round(max(total_ms)::numeric, 2) as max_total_ms,
  count(*) filter (where latency_status in ('slow','failed','attention')) as problem_measurements,
  max(measured_at) as last_measured
from soc_api_latency_measurements
where measured_at > now() - interval '24 hours'
group by endpoint
order by avg_total_ms desc;

create or replace view vw_database_table_health as
select
  relname as table_name,
  n_live_tup,
  n_dead_tup,
  last_vacuum,
  last_autovacuum,
  last_analyze,
  last_autoanalyze,
  pg_size_pretty(pg_total_relation_size(relid)) as total_size,
  pg_total_relation_size(relid) as total_size_bytes
from pg_stat_user_tables
where relname in (
  'threat_events',
  'alerts',
  'integrations',
  'log_source_register',
  'soc_api_latency_measurements',
  'soc_performance_snapshots'
)
order by total_size_bytes desc;

create or replace view vw_capacity_forecast_latest as
select
  forecast_date,
  forecast_window_days,
  current_database_size_bytes,
  current_events,
  avg_events_per_day,
  estimated_bytes_per_event,
  estimated_growth_bytes,
  projected_database_size_bytes,
  capacity_status,
  recommendation,
  updated_at
from soc_capacity_forecasts
where forecast_date = (select max(forecast_date) from soc_capacity_forecasts)
order by forecast_window_days;

create or replace view vw_performance_action_queue as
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
from soc_performance_actions
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;

create or replace view vw_day29_performance_score as
select
  (select database_size_bytes from vw_performance_latest_snapshot) as database_size_bytes,
  (select threat_events_rows from vw_performance_latest_snapshot) as threat_events_rows,
  (select events_24h from vw_performance_latest_snapshot) as events_24h,
  (select avg_events_per_day_7d from vw_performance_latest_snapshot) as avg_events_per_day_7d,
  (select avg_api_latency_ms from vw_performance_latest_snapshot) as avg_api_latency_ms,
  (select slow_api_endpoints from vw_performance_latest_snapshot) as slow_api_endpoints,
  (select dead_tuples_total from vw_performance_latest_snapshot) as dead_tuples_total,
  (select old_events_beyond_retention from vw_performance_latest_snapshot) as old_events_beyond_retention,
  (select count(*) from soc_capacity_forecasts where forecast_date = current_date and capacity_status in ('watch','attention')) as capacity_attention_items,
  (select count(*) from soc_performance_actions where action_status = 'open') as open_performance_actions;

select * from vw_day29_performance_score;
SQL
