#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 29 Performance, Retention, and Capacity Check"
echo "============================================================"

echo
echo "=== 1. API latency measurement ==="
./measure-api-latency.sh

echo
echo "=== 2. Capture performance snapshot ==="
./capture-performance-snapshot.sh

echo
echo "=== 3. Verify retention posture ==="
./verify-retention-performance.sh

echo
echo "=== 4. Run safe PostgreSQL optimization ==="
./optimize-postgres-safe.sh

echo
echo "=== 5. Generate capacity forecast, actions, and report ==="
./generate-capacity-forecast.sh
./generate-performance-actions.sh
./ensure-day29-performance-views.sh
./generate-performance-capacity-report.sh >/tmp/day29-performance-report.out
tail -5 /tmp/day29-performance-report.out

echo
echo "=== 6. Day 29 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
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

select
  endpoint,
  http_code,
  total_ms,
  latency_status,
  measured_at
from vw_api_latency_latest
order by endpoint;

select
  table_name,
  n_live_tup,
  n_dead_tup,
  total_size,
  last_vacuum,
  last_autovacuum,
  last_analyze,
  last_autoanalyze
from vw_database_table_health;

select
  forecast_window_days,
  avg_events_per_day,
  pg_size_pretty(projected_database_size_bytes::bigint) as projected_database_size,
  capacity_status,
  recommendation
from vw_capacity_forecast_latest;

select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  target_date,
  timeline_status
from vw_performance_action_queue;
SQL

echo
echo "=== 7. Required Day 29 files ==="
ls -lh \
  measure-api-latency.sh \
  capture-performance-snapshot.sh \
  verify-retention-performance.sh \
  optimize-postgres-safe.sh \
  generate-capacity-forecast.sh \
  generate-performance-actions.sh \
  ensure-day29-performance-views.sh \
  generate-performance-capacity-report.sh \
  performance-action.sh \
  performance-capacity-runner.sh \
  performance-capacity-runner-locked.sh \
  grafana-dashboards/day29-performance-capacity-dashboard.json

echo
echo "=== 8. Cron ==="
crontab -l | grep -E 'performance-capacity-runner|optimize-postgres-safe' || true

echo
echo "=== 9. Latest performance reports ==="
ls -lh reports/performance 2>/dev/null | tail -10 || true

echo
echo "============================================================"
echo "DAY 29 RESULT"
echo "============================================================"
echo "PASS: Day 29 performance tuning, retention verification, API latency review, and capacity planning created."
echo "Review open performance actions and capacity forecasts before proceeding."
echo "============================================================"
