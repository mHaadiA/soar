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
echo "CyberSOC Capacity Forecast"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
-- Drop dependent Day 29 views before changing numeric column types.
drop view if exists vw_day29_performance_score;
drop view if exists vw_capacity_forecast_latest;

create table if not exists soc_capacity_forecasts (
  id text primary key,
  forecast_date date default current_date,
  forecast_window_days integer not null,
  current_database_size_bytes numeric(30,2) default 0,
  current_events numeric(30,2) default 0,
  avg_events_per_day numeric(30,2),
  estimated_bytes_per_event numeric(30,2),
  estimated_growth_bytes numeric(30,2),
  projected_database_size_bytes numeric(30,2),
  capacity_status text default 'unknown',
  recommendation text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

alter table soc_capacity_forecasts
  alter column current_database_size_bytes type numeric(30,2) using current_database_size_bytes::numeric,
  alter column current_events type numeric(30,2) using current_events::numeric,
  alter column avg_events_per_day type numeric(30,2) using avg_events_per_day::numeric,
  alter column estimated_bytes_per_event type numeric(30,2) using estimated_bytes_per_event::numeric,
  alter column estimated_growth_bytes type numeric(30,2) using estimated_growth_bytes::numeric,
  alter column projected_database_size_bytes type numeric(30,2) using projected_database_size_bytes::numeric;

with base as (
  select
    pg_database_size(current_database())::numeric as db_size,
    coalesce((select count(*) from threat_events), 0)::numeric as total_events,
    coalesce((select count(*) from threat_events where timestamp > now() - interval '7 days'), 0)::numeric / 7 as avg_events_day,
    case
      when coalesce((select count(*) from threat_events), 0) = 0 then 0::numeric
      else pg_total_relation_size('threat_events'::regclass)::numeric
           / nullif((select count(*) from threat_events)::numeric, 0)
    end as bytes_per_event
),
forecast_windows as (
  select 30::integer as days
  union all select 90
  union all select 180
  union all select 365
),
forecast as (
  select
    days,
    db_size,
    total_events,
    round(avg_events_day, 2) as avg_events_day,
    round(bytes_per_event, 2) as bytes_per_event,
    round(avg_events_day * days * bytes_per_event, 2) as growth_bytes,
    round(db_size + (avg_events_day * days * bytes_per_event), 2) as projected_bytes
  from base, forecast_windows
)
insert into soc_capacity_forecasts (
  id,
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
  created_at,
  updated_at
)
select
  'CAP-' || to_char(current_date, 'YYYYMMDD') || '-' || days,
  current_date,
  days,
  db_size,
  total_events,
  avg_events_day,
  bytes_per_event,
  growth_bytes,
  projected_bytes,
  case
    when projected_bytes > 100::numeric * 1024 * 1024 * 1024 then 'attention'
    when projected_bytes > 50::numeric * 1024 * 1024 * 1024 then 'watch'
    else 'normal'
  end,
  case
    when avg_events_day = 0 then 'No recent events. Validate ingestion before capacity planning.'
    when projected_bytes > 100::numeric * 1024 * 1024 * 1024 then 'Plan storage expansion, partitioning, or retention tightening.'
    when projected_bytes > 50::numeric * 1024 * 1024 * 1024 then 'Monitor growth and validate retention jobs.'
    else 'Capacity appears acceptable for this forecast window.'
  end,
  now(),
  now()
from forecast
on conflict (id) do update set
  current_database_size_bytes = excluded.current_database_size_bytes,
  current_events = excluded.current_events,
  avg_events_per_day = excluded.avg_events_per_day,
  estimated_bytes_per_event = excluded.estimated_bytes_per_event,
  estimated_growth_bytes = excluded.estimated_growth_bytes,
  projected_database_size_bytes = excluded.projected_database_size_bytes,
  capacity_status = excluded.capacity_status,
  recommendation = excluded.recommendation,
  updated_at = now();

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

select
  forecast_date,
  forecast_window_days,
  round(current_database_size_bytes / 1024 / 1024 / 1024, 2) as current_db_gb,
  current_events,
  avg_events_per_day,
  estimated_bytes_per_event,
  round(estimated_growth_bytes / 1024 / 1024 / 1024, 2) as estimated_growth_gb,
  round(projected_database_size_bytes / 1024 / 1024 / 1024, 2) as projected_db_gb,
  capacity_status,
  recommendation
from soc_capacity_forecasts
where forecast_date = current_date
order by forecast_window_days;
SQL

echo
echo "Capacity forecast completed."
