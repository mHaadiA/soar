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
echo "CyberSOC Performance Snapshot"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
insert into soc_performance_snapshots (
  id,
  snapshot_time,
  database_size_bytes,
  threat_events_size_bytes,
  alerts_size_bytes,
  threat_events_rows,
  alerts_rows,
  events_24h,
  events_7d,
  avg_events_per_day_7d,
  open_alerts,
  avg_api_latency_ms,
  slow_api_endpoints,
  dead_tuples_total,
  retention_days,
  old_events_beyond_retention,
  oldest_event,
  newest_event,
  created_at
)
select
  'PERF-' || to_char(now(), 'YYYYMMDD-HH24MI'),
  now(),
  pg_database_size(current_database()),
  coalesce(pg_total_relation_size('threat_events'::regclass), 0),
  coalesce(pg_total_relation_size('alerts'::regclass), 0),
  coalesce((select count(*) from threat_events), 0),
  coalesce((select count(*) from alerts), 0),
  coalesce((select count(*) from threat_events where timestamp > now() - interval '24 hours'), 0),
  coalesce((select count(*) from threat_events where timestamp > now() - interval '7 days'), 0),
  round(coalesce((select count(*) from threat_events where timestamp > now() - interval '7 days'), 0)::numeric / 7, 2),
  coalesce((select count(*) from alerts where status = 'open'), 0),
  coalesce((select round(avg(total_ms)::numeric, 2) from soc_api_latency_measurements where measured_at > now() - interval '1 hour'), 0),
  coalesce((select count(*) from soc_api_latency_measurements where measured_at > now() - interval '1 hour' and latency_status in ('slow','failed','attention')), 0),
  coalesce((select sum(n_dead_tup) from pg_stat_user_tables), 0),
  coalesce((select retention_days from soc_retention_policy where id = 'RETENTION-THREAT-EVENTS'), 30),
  coalesce((
    select count(*)
    from threat_events
    where timestamp < now() - ((coalesce((select retention_days from soc_retention_policy where id = 'RETENTION-THREAT-EVENTS'), 30))::text || ' days')::interval
  ), 0),
  (select min(timestamp) from threat_events),
  (select max(timestamp) from threat_events),
  now()
on conflict (id) do update set
  snapshot_time = excluded.snapshot_time,
  database_size_bytes = excluded.database_size_bytes,
  threat_events_size_bytes = excluded.threat_events_size_bytes,
  alerts_size_bytes = excluded.alerts_size_bytes,
  threat_events_rows = excluded.threat_events_rows,
  alerts_rows = excluded.alerts_rows,
  events_24h = excluded.events_24h,
  events_7d = excluded.events_7d,
  avg_events_per_day_7d = excluded.avg_events_per_day_7d,
  open_alerts = excluded.open_alerts,
  avg_api_latency_ms = excluded.avg_api_latency_ms,
  slow_api_endpoints = excluded.slow_api_endpoints,
  dead_tuples_total = excluded.dead_tuples_total,
  retention_days = excluded.retention_days,
  old_events_beyond_retention = excluded.old_events_beyond_retention,
  oldest_event = excluded.oldest_event,
  newest_event = excluded.newest_event;

select *
from soc_performance_snapshots
order by snapshot_time desc
limit 5;

select
  relname,
  n_live_tup,
  n_dead_tup,
  last_vacuum,
  last_autovacuum,
  last_analyze,
  last_autoanalyze
from pg_stat_user_tables
where relname in ('threat_events','alerts','integrations','log_source_register')
order by relname;
SQL
