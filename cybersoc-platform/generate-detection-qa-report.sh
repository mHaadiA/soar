#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/detection-qa"
OUT="$OUT_DIR/day24-detection-qa-report-$TS.md"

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

./update-mitre-coverage.sh >/tmp/day24-mitre.log 2>&1 || true
./generate-detection-qa-findings.sh >/tmp/day24-findings.log 2>&1 || true

{
  echo "# CyberSOC Day 24 Detection Engineering QA Report"
  echo
  echo "**Generated:** $(date)"
  echo
  echo "## 1. Detection QA Score"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Detection QA score query skipped." >> "$OUT"
select * from vw_day24_detection_qa_score;
SQL

{
  echo
  echo "## 2. Latest Detection QA Run"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Latest run query skipped." >> "$OUT"
select id, run_status, total_tests, passed_tests, failed_tests, warning_tests, run_started_at, run_completed_at
from vw_detection_qa_latest_run;
SQL

{
  echo
  echo "## 3. Latest Test Results"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Latest results query skipped." >> "$OUT"
select
  test_case_id,
  rule_id,
  expected_alert_title,
  expected_severity,
  synthetic_source_ip,
  matched_alert_count,
  result_status,
  result_summary
from vw_detection_qa_latest_results;
SQL

{
  echo
  echo "## 4. MITRE Coverage Summary"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "MITRE summary query skipped." >> "$OUT"
select * from vw_mitre_coverage_summary;
SQL

{
  echo
  echo "## 5. Detection QA Findings"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "QA findings query skipped." >> "$OUT"
select
  id,
  finding_area,
  finding_title,
  rule_id,
  severity,
  finding_status,
  owner_team,
  target_date,
  timeline_status
from vw_detection_qa_findings_queue
limit 50;
SQL

{
  echo
  echo "## 6. Recommended Detection Engineering Actions"
  echo
  echo "- Review any failed synthetic test cases."
  echo "- Confirm thresholds in promote-alerts.sh for rules that did not trigger."
  echo "- Confirm WAF promotion logic if WAF synthetic test shows warning."
  echo "- Map unmapped alerts to MITRE tactic/technique."
  echo "- Review high-noise tuning candidates before enabling suppressions."
  echo "- Expand test cases as new rules are added."
} >> "$OUT"

echo "Detection QA report generated: $OUT"
ls -lh "$OUT"
