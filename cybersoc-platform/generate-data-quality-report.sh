#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/data-quality"
OUT="$OUT_DIR/day25-data-quality-parser-hardening-$TS.md"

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
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

./normalize-source-types.sh >/tmp/day25-normalize-report.log 2>&1 || true
./capture-data-quality-snapshot.sh >/tmp/day25-dq-snapshot.log 2>&1 || true
./generate-parser-hardening-findings.sh >/tmp/day25-parser-findings.log 2>&1 || true

{
  echo "# CyberSOC Day 25 Data Quality and Parser Hardening Report"
  echo
  echo "**Generated:** $(date)"
  echo
  echo "## 1. Data Quality Score"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Data quality score query skipped." >> "$OUT"
select * from vw_day25_data_quality_score;
SQL

{
  echo
  echo "## 2. Data Quality by Source"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Data quality by source query skipped." >> "$OUT"
select
  source,
  normalized_source_type,
  vendor,
  product,
  parser_name,
  events_24h,
  parsed_events_24h,
  enriched_events_24h,
  with_src_ip,
  with_dst_ip,
  with_action,
  avg_parser_quality,
  last_seen
from vw_data_quality_by_source
limit 50;
SQL

{
  echo
  echo "## 3. Data Quality by Parser"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Data quality by parser query skipped." >> "$OUT"
select
  parser_name,
  normalized_source_type,
  vendor,
  product,
  events_24h,
  enriched_events_24h,
  avg_parser_quality,
  missing_src_ip,
  missing_dst_ip,
  missing_action,
  last_seen
from vw_data_quality_by_parser
limit 50;
SQL

{
  echo
  echo "## 4. Source Normalization Coverage"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Normalization coverage query skipped." >> "$OUT"
select * from vw_source_normalization_coverage;
SQL

{
  echo
  echo "## 5. Parser Hardening Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Parser hardening query skipped." >> "$OUT"
select
  id,
  finding_area,
  finding_title,
  source_type,
  source_ip,
  severity,
  finding_status,
  target_date,
  timeline_status,
  recommendation
from vw_parser_hardening_queue
limit 50;
SQL

{
  echo
  echo "## 6. Parser Regression Latest Results"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Parser regression query skipped." >> "$OUT"
select
  test_name,
  source_type,
  parser_name,
  parser_quality,
  result_status,
  missing_fields,
  result_summary
from vw_parser_regression_latest_results;
SQL

{
  echo
  echo "## 7. Recommended Parser Hardening Actions"
  echo
  echo "- Prioritize sources with high event volume and low parser coverage."
  echo "- Add or improve parser logic for missing src_ip, dst_ip, and event_action."
  echo "- Ensure Fortinet and WAF parsers pass regression tests after every change."
  echo "- Keep log_source_register updated for every new source."
  echo "- Align normalized_source_type and normalized_type with SOC taxonomy."
} >> "$OUT"

echo "Data quality report generated: $OUT"
ls -lh "$OUT"
