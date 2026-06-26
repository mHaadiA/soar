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
echo "CyberSOC Performance Action Generator"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
insert into soc_performance_actions (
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
  'PERF-ACTION-RETENTION-OLD-EVENTS',
  'Retention',
  'Events older than configured retention exist',
  'high',
  'Platform Team',
  'open',
  'Run purge-30d-events.sh and verify retention policy execution.',
  'Old events beyond retention=' || old_events_beyond_retention,
  current_date + 3,
  now(),
  now()
from soc_performance_snapshots
where snapshot_time = (select max(snapshot_time) from soc_performance_snapshots)
  and old_events_beyond_retention > 0
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_performance_actions (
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
  'PERF-ACTION-SLOW-API',
  'API Performance',
  'Slow or failed API endpoints detected',
  'medium',
  'Platform Team',
  'open',
  'Review backend/API shim logs, database query latency, and NGINX proxy timeout settings.',
  'Slow endpoints in last snapshot=' || slow_api_endpoints || ', avg_api_latency_ms=' || avg_api_latency_ms,
  current_date + 7,
  now(),
  now()
from soc_performance_snapshots
where snapshot_time = (select max(snapshot_time) from soc_performance_snapshots)
  and slow_api_endpoints > 0
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_performance_actions (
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
  'PERF-ACTION-DEAD-TUPLES',
  'Database Maintenance',
  'High dead tuple count observed',
  'medium',
  'Platform Team',
  'open',
  'Run optimize-postgres-safe.sh and review autovacuum settings.',
  'dead_tuples_total=' || dead_tuples_total,
  current_date + 7,
  now(),
  now()
from soc_performance_snapshots
where snapshot_time = (select max(snapshot_time) from soc_performance_snapshots)
  and dead_tuples_total > 100000
on conflict (id) do update set
  action_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_performance_actions (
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
  'PERF-ACTION-CAPACITY-WATCH',
  'Capacity',
  'Capacity forecast requires attention',
  'medium',
  'Platform Team / Management',
  'open',
  recommendation,
  'Forecast window=' || forecast_window_days || ', projected=' || projected_database_size_bytes,
  current_date + 30,
  now(),
  now()
from soc_capacity_forecasts
where forecast_date = current_date
  and capacity_status in ('watch','attention')
order by forecast_window_days desc
limit 1
on conflict (id) do update set
  action_status = 'open',
  recommendation = excluded.recommendation,
  evidence = excluded.evidence,
  updated_at = now();

select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  target_date,
  recommendation,
  evidence
from soc_performance_actions
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;
SQL
