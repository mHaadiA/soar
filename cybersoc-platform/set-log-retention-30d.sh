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
echo "CyberSOC Log Retention Change"
echo "Setting threat_events retention to ${RETENTION_DAYS} days"
echo "============================================================"

echo
echo "=== 1. Create/update retention policy table ==="

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
create table if not exists soc_retention_policy (
  id text primary key,
  policy_name text not null,
  table_name text not null,
  timestamp_column text not null,
  retention_days integer not null,
  enabled boolean default true,
  last_run_at timestamptz,
  next_run_at timestamptz,
  notes text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

alter table soc_retention_policy add column if not exists policy_name text;
alter table soc_retention_policy add column if not exists table_name text;
alter table soc_retention_policy add column if not exists timestamp_column text;
alter table soc_retention_policy add column if not exists retention_days integer;
alter table soc_retention_policy add column if not exists enabled boolean default true;
alter table soc_retention_policy add column if not exists last_run_at timestamptz;
alter table soc_retention_policy add column if not exists next_run_at timestamptz;
alter table soc_retention_policy add column if not exists notes text;
alter table soc_retention_policy add column if not exists created_at timestamptz default now();
alter table soc_retention_policy add column if not exists updated_at timestamptz default now();

insert into soc_retention_policy (
  id,
  policy_name,
  table_name,
  timestamp_column,
  retention_days,
  enabled,
  next_run_at,
  notes,
  created_at,
  updated_at
)
values (
  'RETENTION-THREAT-EVENTS',
  'Threat Events / Log Retention',
  'threat_events',
  'timestamp',
  ${RETENTION_DAYS},
  true,
  date_trunc('day', now()) + interval '1 day' + interval '2 hours',
  'Keep CyberSOC raw/enriched threat events for ${RETENTION_DAYS} days.',
  now(),
  now()
)
on conflict (id) do update set
  policy_name = excluded.policy_name,
  table_name = excluded.table_name,
  timestamp_column = excluded.timestamp_column,
  retention_days = excluded.retention_days,
  enabled = excluded.enabled,
  next_run_at = excluded.next_run_at,
  notes = excluded.notes,
  updated_at = now();

select id, policy_name, table_name, timestamp_column, retention_days, enabled, next_run_at, notes
from soc_retention_policy
where id = 'RETENTION-THREAT-EVENTS';
SQL

echo
echo "=== 2. Create 30-day purge script ==="

cat > purge-30d-events.sh <<'PURGE'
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
PURGE

chmod +x purge-30d-events.sh

echo
echo "=== 3. Install daily cron at 02:00 ==="

(
  crontab -l 2>/dev/null | \
    grep -v 'purge-24h-events.sh' | \
    grep -v 'purge-30d-events.sh'

  echo "0 2 * * * cd /home/sajjad/cybersoc-platform && ./purge-30d-events.sh >> /tmp/cybersoc-retention-30d.log 2>&1"
) | crontab -

echo
echo "=== 4. Verification ==="

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
select id, policy_name, table_name, retention_days, enabled, last_run_at, next_run_at
from soc_retention_policy
where id = 'RETENTION-THREAT-EVENTS';

select
  count(*) as total_events,
  count(*) filter (where timestamp >= now() - interval '24 hours') as events_24h,
  count(*) filter (where timestamp >= now() - interval '30 days') as events_within_30_days,
  count(*) filter (where timestamp < now() - interval '30 days') as events_older_than_30_days,
  min(timestamp) as oldest_event,
  max(timestamp) as newest_event
from threat_events;
SQL

echo
echo "=== 5. Cron confirmation ==="
crontab -l | grep 'purge-30d-events.sh' || true

echo
echo "Retention policy is now set to ${RETENTION_DAYS} days."

if [ "${RUN_PURGE_NOW:-0}" = "1" ]; then
  echo
  echo "RUN_PURGE_NOW=1 detected. Running purge now..."
  ./purge-30d-events.sh
else
  echo
  echo "No immediate purge was run."
  echo "To purge older-than-30-day events now, run:"
  echo "RUN_PURGE_NOW=1 ./set-log-retention-30d.sh"
  echo
  echo "Or run directly:"
  echo "./purge-30d-events.sh"
fi
