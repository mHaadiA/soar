#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

RETENTION_DAYS=30

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC 30-Day Event Retention Purge"
echo "Deleting threat_events older than ${RETENTION_DAYS} days"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
select
  count(*) as total_events_before,
  count(*) filter (where timestamp < now() - interval '${RETENTION_DAYS} days') as events_older_than_${RETENTION_DAYS}_days,
  min(timestamp) as oldest_event,
  max(timestamp) as newest_event
from threat_events;

with deleted as (
  delete from threat_events
  where timestamp < now() - interval '${RETENTION_DAYS} days'
  returning 1
)
select count(*) as deleted_events from deleted;

update soc_retention_policy
set
  last_run_at = now(),
  next_run_at = date_trunc('day', now()) + interval '1 day' + interval '2 hours',
  updated_at = now()
where id = 'RETENTION-THREAT-EVENTS';

vacuum analyze threat_events;

select
  count(*) as total_events_after,
  count(*) filter (where timestamp < now() - interval '${RETENTION_DAYS} days') as remaining_events_older_than_${RETENTION_DAYS}_days,
  min(timestamp) as oldest_event,
  max(timestamp) as newest_event
from threat_events;

select id, retention_days, enabled, last_run_at, next_run_at
from soc_retention_policy
where id = 'RETENTION-THREAT-EVENTS';
SQL

echo "30-day event retention purge completed."
