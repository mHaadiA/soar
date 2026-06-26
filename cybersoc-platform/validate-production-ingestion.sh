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
echo "CyberSOC Production Ingestion Validation"
echo "============================================================"

echo
echo "=== Run enrichment and source-health update ==="
./enrich-events.sh 2>/dev/null || true
./promote-enriched-alerts-locked.sh 2>/dev/null || true
./update-production-source-health.sh 2>/dev/null || true

echo
echo "=== Events last 24h ==="
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  count(*) as total_events_24h,
  min(timestamp) as oldest_24h,
  max(timestamp) as newest_24h,
  count(*) filter (where parser_name is not null) as parsed_events_24h,
  count(*) filter (where vendor = 'fortinet') as fortinet_events_24h,
  count(*) filter (where normalized_source_type = 'waf') as waf_events_24h
from threat_events
where timestamp > now() - interval '24 hours';

select
  source,
  count(*) as events,
  count(*) filter (where parser_name is not null) as parsed_events,
  max(timestamp) as latest_seen
from threat_events
where timestamp > now() - interval '24 hours'
group by source
order by events desc
limit 20;
SQL

echo
echo "=== Registered source ingestion health ==="
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  source_name,
  source_ip,
  source_type,
  parser_status,
  onboarding_status,
  criticality,
  events_24h,
  parsed_events_24h,
  latest_event_seen,
  ingestion_status
from vw_log_source_ingestion_health
order by
  case criticality when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  source_name;
SQL

echo
echo "=== Day 18 pilot status ==="
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  id,
  pilot_area,
  pilot_name,
  source_ip,
  pilot_status,
  target_date,
  evidence_summary
from soc_pilot_onboarding
order by priority, target_date, id;
SQL

echo
echo "Validation completed."
