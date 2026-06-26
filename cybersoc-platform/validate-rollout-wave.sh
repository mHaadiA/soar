#!/usr/bin/env bash
set -e

WAVE_ID="${1:-WAVE-01-CRITICAL-NETWORK}"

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
echo "CyberSOC Rollout Wave Validation"
echo "Wave: $WAVE_ID"
echo "============================================================"

./enrich-events.sh 2>/dev/null || true
./promote-enriched-alerts-locked.sh 2>/dev/null || true
./update-production-source-health.sh 2>/dev/null || true

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_rollout_items r
set
  events_24h = coalesce(x.events_24h, 0),
  parsed_events_24h = coalesce(x.parsed_events_24h, 0),
  last_seen = x.last_seen,
  validation_status = case
    when coalesce(x.events_24h, 0) > 0 and coalesce(x.parsed_events_24h, 0) > 0 then 'validated'
    when coalesce(x.events_24h, 0) > 0 then 'partial'
    when r.onboarding_status in ('planned','not_started') then r.validation_status
    else 'no_events'
  end,
  acceptance_status = case
    when coalesce(x.events_24h, 0) > 0 and coalesce(x.parsed_events_24h, 0) > 0 then 'ready_for_acceptance'
    else r.acceptance_status
  end,
  updated_at = now()
from (
  select
    r.id,
    count(te.id) filter (where te.timestamp > now() - interval '24 hours') as events_24h,
    count(te.id) filter (where te.timestamp > now() - interval '24 hours' and te.parser_name is not null) as parsed_events_24h,
    max(te.timestamp) as last_seen
  from soc_rollout_items r
  left join threat_events te
    on te.source = r.source_ip
    or te.src_ip = r.source_ip
    or te.dst_ip = r.source_ip
    or te.destination = r.source_ip
    or lower(te.description) like '%' || lower(coalesce(r.hostname,'')) || '%'
  where r.wave_id = '$WAVE_ID'
  group by r.id
) x
where r.id = x.id;

update soc_rollout_waves w
set
  actual_start = coalesce(actual_start, now()),
  wave_status = case
    when exists (
      select 1 from soc_rollout_items i
      where i.wave_id = w.id
        and i.validation_status in ('validated','partial')
    ) then 'in_progress'
    else w.wave_status
  end,
  updated_at = now()
where w.id = '$WAVE_ID';

select
  id,
  item_name,
  item_type,
  source_ip,
  hostname,
  onboarding_status,
  validation_status,
  acceptance_status,
  events_24h,
  parsed_events_24h,
  last_seen
from soc_rollout_items
where wave_id = '$WAVE_ID'
order by criticality, item_name;
SQL
