#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 24 Detection Engineering QA Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day24-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run detection QA tests ==="
./run-detection-qa-tests.sh

echo
echo "=== 3. Update MITRE coverage and QA findings ==="
./update-mitre-coverage.sh
./generate-detection-qa-findings.sh
./generate-detection-qa-report.sh >/tmp/day24-report.out
tail -5 /tmp/day24-report.out

echo
echo "=== 4. Day 24 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day24_detection_qa_score;

select
  id,
  run_status,
  total_tests,
  passed_tests,
  failed_tests,
  warning_tests,
  run_started_at,
  run_completed_at
from vw_detection_qa_latest_run;

select
  test_case_id,
  rule_id,
  expected_alert_title,
  matched_alert_count,
  result_status,
  result_summary
from vw_detection_qa_latest_results;

select
  mitre_tactic,
  coverage_status,
  techniques,
  rules,
  alerts_24h,
  alerts_7d
from vw_mitre_coverage_summary;

select
  id,
  finding_area,
  finding_title,
  rule_id,
  severity,
  finding_status,
  target_date,
  timeline_status
from vw_detection_qa_findings_queue
limit 30;
SQL

echo
echo "=== 5. Required Day 24 files ==="
ls -lh \
  run-detection-qa-tests.sh \
  update-mitre-coverage.sh \
  generate-detection-qa-findings.sh \
  generate-detection-qa-report.sh \
  detection-qa-action.sh \
  detection-qa-runner.sh \
  detection-qa-runner-locked.sh \
  grafana-dashboards/day24-detection-engineering-qa-dashboard.json

echo
echo "=== 6. Cron ==="
crontab -l | grep detection-qa-runner || true

echo
echo "=== 7. Latest reports ==="
ls -lh reports/detection-qa 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 24 RESULT"
echo "============================================================"
echo "PASS: Day 24 detection engineering QA framework created."
echo "Review failed or warning tests before treating detection coverage as production-accepted."
echo "============================================================"
