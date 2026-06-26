#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 26 Compliance Evidence and Regulator Reporting Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day26-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run compliance jobs ==="
./collect-compliance-evidence.sh
./generate-compliance-gaps.sh
./generate-regulator-ready-report.sh "CyberSOC Day 26 Regulator-Ready Report" >/tmp/day26-regulator-report.out
tail -5 /tmp/day26-regulator-report.out

echo
echo "=== 3. Ensure Day 26 views ==="
./ensure-day26-compliance-views.sh

echo
echo "=== 4. Day 26 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day26_compliance_score;

select
  framework_name,
  control_id,
  control_title,
  implementation_status,
  responsible_team,
  risk_level,
  open_gaps
from vw_compliance_control_detail_day26
order by control_id;

select
  id,
  control_ref,
  gap_title,
  severity,
  owner_team,
  target_date,
  gap_status,
  timeline_status
from vw_compliance_gap_queue
limit 30;

select
  id,
  run_status,
  total_evidence_items,
  collected_items,
  failed_items,
  output_dir,
  run_started_at,
  run_completed_at
from vw_compliance_evidence_latest_runs
limit 5;

select
  id,
  report_title,
  report_status,
  report_file,
  report_period_start,
  report_period_end
from vw_regulator_report_queue
limit 10;
SQL

echo
echo "=== 5. Required Day 26 files ==="
ls -lh \
  collect-compliance-evidence.sh \
  generate-compliance-gaps.sh \
  generate-regulator-ready-report.sh \
  compliance-action.sh \
  compliance-runner.sh \
  compliance-runner-locked.sh \
  grafana-dashboards/day26-compliance-evidence-dashboard.json

echo
echo "=== 6. Cron ==="
crontab -l | grep compliance-runner || true

echo
echo "=== 7. Latest reports ==="
ls -lh reports/compliance-evidence 2>/dev/null | tail -5 || true
ls -lh reports/regulator 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 26 RESULT"
echo "============================================================"
echo "PASS: Day 26 compliance evidence automation and regulator-ready reporting framework created."
echo "Review open compliance gaps and approve regulator-ready report before external sharing."
echo "============================================================"
