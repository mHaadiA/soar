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
echo "CyberSOC Retention Verification"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  id,
  policy_name,
  table_name,
  timestamp_column,
  retention_days,
  enabled,
  last_run_at,
  next_run_at,
  notes
from soc_retention_policy
order by id;

select
  count(*) as total_events,
  count(*) filter (where timestamp >= now() - interval '24 hours') as events_24h,
  count(*) filter (where timestamp >= now() - interval '7 days') as events_7d,
  count(*) filter (where timestamp >= now() - interval '30 days') as events_30d,
  count(*) filter (where timestamp < now() - interval '30 days') as events_older_than_30d,
  min(timestamp) as oldest_event,
  max(timestamp) as newest_event
from threat_events;

select
  pg_size_pretty(pg_total_relation_size('threat_events')) as threat_events_total_size,
  pg_size_pretty(pg_relation_size('threat_events')) as threat_events_table_size,
  pg_size_pretty(pg_indexes_size('threat_events')) as threat_events_indexes_size;

select
  case
    when exists (
      select 1 from threat_events where timestamp < now() - interval '30 days'
    ) then 'ATTENTION: events older than 30 days exist'
    else 'OK: no events older than 30 days found'
  end as retention_status;
SQL
