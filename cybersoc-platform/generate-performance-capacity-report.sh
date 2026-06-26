#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/performance"
OUT="$OUT_DIR/day29-performance-capacity-$TS.md"
mkdir -p "$OUT_DIR"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

run_psql() {
  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

./measure-api-latency.sh >/tmp/day29-api-latency.out 2>&1 || true
./capture-performance-snapshot.sh >/tmp/day29-performance-snapshot.out 2>&1 || true
./generate-capacity-forecast.sh >/tmp/day29-capacity-forecast.out 2>&1 || true
./generate-performance-actions.sh >/tmp/day29-performance-actions.out 2>&1 || true
./ensure-day29-performance-views.sh >/tmp/day29-performance-views.out 2>&1

{
  echo "# CyberSOC Day 29 Performance, Retention, and Capacity Report"
  echo
  echo "**Generated:** $(date)"
  echo
  echo "## 1. Performance Score"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Performance score query failed." >> "$OUT"
select
  pg_size_pretty(database_size_bytes) as database_size,
  threat_events_rows,
  events_24h,
  avg_events_per_day_7d,
  avg_api_latency_ms,
  slow_api_endpoints,
  dead_tuples_total,
  old_events_beyond_retention,
  capacity_attention_items,
  open_performance_actions
from vw_day29_performance_score;
SQL

{
  echo
  echo "## 2. Latest API Latency"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "API latency query failed." >> "$OUT"
select *
from vw_api_latency_latest
order by endpoint;
SQL

{
  echo
  echo "## 3. API Latency Summary 24h"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "API latency summary query failed." >> "$OUT"
select *
from vw_api_latency_summary;
SQL

{
  echo
  echo "## 4. Database Table Health"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "DB table health query failed." >> "$OUT"
select *
from vw_database_table_health;
SQL

{
  echo
  echo "## 5. Retention Verification"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Retention query failed." >> "$OUT"
select
  id,
  policy_name,
  table_name,
  retention_days,
  enabled,
  last_run_at,
  next_run_at
from soc_retention_policy
order by id;

select
  count(*) as total_events,
  count(*) filter (where timestamp >= now() - interval '24 hours') as events_24h,
  count(*) filter (where timestamp >= now() - interval '30 days') as events_30d,
  count(*) filter (where timestamp < now() - interval '30 days') as events_older_than_30d,
  min(timestamp) as oldest_event,
  max(timestamp) as newest_event
from threat_events;
SQL

{
  echo
  echo "## 6. Capacity Forecast"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Capacity forecast query failed." >> "$OUT"
select
  forecast_date,
  forecast_window_days,
  pg_size_pretty(current_database_size_bytes) as current_database_size,
  current_events,
  avg_events_per_day,
  estimated_bytes_per_event,
  pg_size_pretty(estimated_growth_bytes::bigint) as estimated_growth,
  pg_size_pretty(projected_database_size_bytes::bigint) as projected_database_size,
  capacity_status,
  recommendation
from vw_capacity_forecast_latest;
SQL

{
  echo
  echo "## 7. Performance Action Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Performance action query failed." >> "$OUT"
select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  target_date,
  timeline_status,
  recommendation,
  evidence
from vw_performance_action_queue;
SQL

{
  echo
  echo "## 8. Recommended Actions"
  echo
  echo "- Review any slow API endpoints."
  echo "- Confirm retention job removes data older than 30 days."
  echo "- Monitor database size and forecasted growth."
  echo "- Run safe optimization after high ingestion or large cleanup."
  echo "- Consider table partitioning if event volume grows significantly."
} >> "$OUT"

echo "Performance and capacity report generated: $OUT"
ls -lh "$OUT"
