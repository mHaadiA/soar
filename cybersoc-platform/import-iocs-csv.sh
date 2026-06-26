#!/usr/bin/env bash
set -e

CSV_FILE="$1"

if [ -z "$CSV_FILE" ]; then
  echo "Usage: ./import-iocs-csv.sh imports/threat-intel/ioc-file.csv"
  exit 1
fi

if [ ! -f "$CSV_FILE" ]; then
  echo "CSV not found: $CSV_FILE"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

BATCH_ID="IOC-BATCH-$(date +%Y%m%d-%H%M%S)"

docker cp "$CSV_FILE" cybersoc-platform-postgres-1:/tmp/ioc-import.csv

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
drop table if exists tmp_ioc_import;

create temporary table tmp_ioc_import (
  indicator_type text,
  indicator_value text,
  source_name text,
  source_reference text,
  threat_actor text,
  malware_family text,
  campaign_name text,
  tlp text,
  confidence integer,
  severity text,
  expiry_days integer,
  tags text
);

copy tmp_ioc_import
from '/tmp/ioc-import.csv'
with (format csv, header true);

insert into soc_threat_iocs (
  id,
  indicator_type,
  indicator_value,
  source_name,
  source_reference,
  threat_actor,
  malware_family,
  campaign_name,
  tlp,
  confidence,
  severity,
  expiry_at,
  status,
  tags,
  raw_context,
  created_at,
  updated_at
)
select
  'IOC-' || upper(md5(lower(coalesce(indicator_type,'') || ':' || coalesce(indicator_value,'') || ':' || coalesce(source_name,'')))),
  lower(trim(indicator_type)),
  trim(indicator_value),
  coalesce(nullif(source_name,''), 'Manual CSV Import'),
  source_reference,
  nullif(threat_actor,''),
  nullif(malware_family,''),
  nullif(campaign_name,''),
  coalesce(nullif(lower(tlp),''), 'amber'),
  coalesce(confidence, 50),
  coalesce(nullif(lower(severity),''), 'medium'),
  now() + (coalesce(expiry_days, 30)::text || ' days')::interval,
  'active',
  case
    when tags is null or trim(tags) = '' then '[]'::jsonb
    else to_jsonb(string_to_array(tags, ','))
  end,
  jsonb_build_object('batch_id', '$BATCH_ID'),
  now(),
  now()
from tmp_ioc_import
where indicator_type is not null
  and indicator_value is not null
  and trim(indicator_value) <> ''
on conflict (indicator_type, indicator_value, source_name) do update set
  source_reference = excluded.source_reference,
  threat_actor = excluded.threat_actor,
  malware_family = excluded.malware_family,
  campaign_name = excluded.campaign_name,
  tlp = excluded.tlp,
  confidence = excluded.confidence,
  severity = excluded.severity,
  expiry_at = excluded.expiry_at,
  status = 'active',
  tags = excluded.tags,
  last_seen = now(),
  updated_at = now();

insert into soc_ioc_import_batches (
  id, source_name, import_type, imported_by, imported_count, failed_count, notes
)
select
  '$BATCH_ID',
  'Manual CSV Import',
  'csv',
  'soc',
  count(*),
  0,
  'Imported from $CSV_FILE'
from tmp_ioc_import;

select '$BATCH_ID' as batch_id, count(*) as imported_rows
from tmp_ioc_import;

select indicator_type, count(*) as iocs
from soc_threat_iocs
group by indicator_type
order by indicator_type;
SQL
