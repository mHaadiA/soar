#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 25 Data Quality and Parser Hardening Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day25-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run Day 25 data quality jobs ==="
./normalize-source-types.sh
./capture-data-quality-snapshot.sh
./generate-parser-hardening-findings.sh
./run-parser-regression-check.sh
./generate-data-quality-report.sh >/tmp/day25-report.out
tail -5 /tmp/day25-report.out

echo
echo "=== 3. Day 25 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day25_data_quality_score;

select
  source,
  normalized_source_type,
  vendor,
  product,
  parser_name,
  events_24h,
  parsed_events_24h,
  enriched_events_24h,
  avg_parser_quality,
  last_seen
from vw_data_quality_by_source
limit 20;

select
  parser_name,
  normalized_source_type,
  vendor,
  product,
  events_24h,
  avg_parser_quality,
  missing_src_ip,
  missing_dst_ip,
  missing_action
from vw_data_quality_by_parser
limit 20;

select
  id,
  finding_area,
  finding_title,
  severity,
  finding_status,
  target_date,
  timeline_status
from vw_parser_hardening_queue
limit 30;

select
  id,
  run_status,
  total_tests,
  passed_tests,
  failed_tests,
  warning_tests,
  run_started_at,
  run_completed_at
from vw_parser_regression_latest_run;

select
  test_name,
  source_type,
  parser_name,
  parser_quality,
  result_status,
  missing_fields
from vw_parser_regression_latest_results;
SQL

echo
echo "=== 4. Required Day 25 files ==="
ls -lh \
  normalize-source-types.sh \
  capture-data-quality-snapshot.sh \
  generate-parser-hardening-findings.sh \
  run-parser-regression-check.sh \
  generate-data-quality-report.sh \
  parser-hardening-action.sh \
  data-quality-runner.sh \
  data-quality-runner-locked.sh \
  LOG-TAXONOMY-AND-PARSER-STANDARD.md \
  grafana-dashboards/day25-data-quality-parser-hardening-dashboard.json

echo
echo "=== 5. Cron ==="
crontab -l | grep data-quality-runner || true

echo
echo "=== 6. Latest data quality reports ==="
ls -lh reports/data-quality 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 25 RESULT"
echo "============================================================"
echo "PASS: Day 25 data quality, parser hardening, taxonomy, and normalization framework created."
echo "Review parser regression failures and parser hardening findings before production acceptance."
echo "============================================================"
