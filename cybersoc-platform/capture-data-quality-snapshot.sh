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
echo "CyberSOC Data Quality Snapshot"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
insert into soc_data_quality_snapshots (
  id,
  snapshot_time,
  window_hours,
  total_events,
  parsed_events,
  enriched_events,
  events_with_vendor,
  events_with_product,
  events_with_src_ip,
  events_with_dst_ip,
  events_with_action,
  events_with_normalized_type,
  avg_parser_quality,
  data_quality_score,
  created_at
)
select
  'DQ-' || to_char(now(), 'YYYYMMDD-HH24MI'),
  now(),
  24,
  count(*),
  count(*) filter (where parser_name is not null),
  count(*) filter (where parsed_fields is not null and parsed_fields <> '{}'::jsonb),
  count(*) filter (where vendor is not null),
  count(*) filter (where product is not null),
  count(*) filter (where src_ip is not null),
  count(*) filter (where dst_ip is not null),
  count(*) filter (where event_action is not null),
  count(*) filter (where normalized_type is not null),
  round(avg(parser_quality)::numeric, 2),
  round(
    (
      (
        case when count(*) = 0 then 0 else count(*) filter (where parser_name is not null)::numeric / count(*) end
        +
        case when count(*) = 0 then 0 else count(*) filter (where parsed_fields is not null and parsed_fields <> '{}'::jsonb)::numeric / count(*) end
        +
        case when count(*) = 0 then 0 else count(*) filter (where src_ip is not null)::numeric / count(*) end
        +
        case when count(*) = 0 then 0 else count(*) filter (where normalized_type is not null)::numeric / count(*) end
      ) / 4
    ) * 100,
    2
  ),
  now()
from threat_events
where timestamp > now() - interval '24 hours'
on conflict (id) do nothing;

select *
from soc_data_quality_snapshots
order by snapshot_time desc
limit 5;
SQL
