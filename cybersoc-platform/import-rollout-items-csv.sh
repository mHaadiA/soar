#!/usr/bin/env bash
set -e

CSV_FILE="$1"

if [ -z "$CSV_FILE" ]; then
  echo "Usage: ./import-rollout-items-csv.sh imports/rollout/rollout-items-template.csv"
  exit 1
fi

if [ ! -f "$CSV_FILE" ]; then
  echo "CSV not found: $CSV_FILE"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

docker cp "$CSV_FILE" cybersoc-platform-postgres-1:/tmp/rollout-items.csv

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
drop table if exists tmp_rollout_items;

create temporary table tmp_rollout_items (
  wave_id text,
  item_name text,
  item_type text,
  source_ip text,
  hostname text,
  owner_team text,
  owner_contact text,
  business_service text,
  criticality text,
  protocol text,
  port integer,
  expected_telemetry text,
  target_date date,
  notes text
);

copy tmp_rollout_items
from '/tmp/rollout-items.csv'
with (format csv, header true);

insert into soc_rollout_items (
  id,
  wave_id,
  item_name,
  item_type,
  source_ip,
  hostname,
  owner_team,
  owner_contact,
  business_service,
  criticality,
  protocol,
  port,
  expected_telemetry,
  onboarding_status,
  validation_status,
  acceptance_status,
  target_date,
  notes,
  created_at,
  updated_at
)
select
  'ROLL-' || upper(md5(coalesce(wave_id,'') || ':' || coalesce(item_name,'') || ':' || coalesce(source_ip,'') || ':' || coalesce(hostname,''))),
  wave_id,
  item_name,
  item_type,
  nullif(source_ip,''),
  nullif(hostname,''),
  nullif(owner_team,''),
  nullif(owner_contact,''),
  nullif(business_service,''),
  coalesce(nullif(criticality,''), 'medium'),
  nullif(protocol,''),
  port,
  nullif(expected_telemetry,''),
  'planned',
  'not_started',
  'pending',
  target_date,
  nullif(notes,''),
  now(),
  now()
from tmp_rollout_items
where wave_id is not null
  and item_name is not null
  and trim(item_name) <> ''
on conflict (id) do update set
  wave_id = excluded.wave_id,
  item_name = excluded.item_name,
  item_type = excluded.item_type,
  source_ip = excluded.source_ip,
  hostname = excluded.hostname,
  owner_team = excluded.owner_team,
  owner_contact = excluded.owner_contact,
  business_service = excluded.business_service,
  criticality = excluded.criticality,
  protocol = excluded.protocol,
  port = excluded.port,
  expected_telemetry = excluded.expected_telemetry,
  target_date = excluded.target_date,
  notes = excluded.notes,
  updated_at = now();

select wave_id, item_type, count(*) as imported_items
from soc_rollout_items
group by wave_id, item_type
order by wave_id, item_type;
SQL

./sync-rollout-log-sources.sh
