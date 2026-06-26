#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 27 Executive Management Pack Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day27-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Ensure prerequisite views ==="
./ensure-day26-compliance-views.sh
./ensure-day27-executive-views.sh

echo
echo "=== 3. Run Day 27 management pack jobs ==="
./create-executive-review-cycle.sh "CyberSOC Day 27 Executive Review"
./update-soc-sla-monitoring.sh
./generate-executive-scorecards.sh
./generate-sla-scorecards.sh
./generate-management-decisions.sh
./generate-executive-management-pack.sh "CyberSOC Day 27 Executive Management Pack" >/tmp/day27-exec-pack.out
tail -5 /tmp/day27-exec-pack.out

echo
echo "=== 4. Day 27 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day27_executive_pack_score;

select
  scorecard_area,
  metric_name,
  metric_value,
  metric_unit,
  target_value,
  score_status
from vw_executive_scorecard_latest;

select
  sla_area,
  total_items,
  within_sla,
  due_soon,
  breached,
  sla_attainment_percent,
  risk_status
from vw_sla_scorecard_latest;

select
  decision_area,
  decision_title,
  decision_owner,
  target_date,
  decision_status,
  timeline_status
from vw_management_decision_queue
limit 30;

select
  id,
  report_title,
  report_status,
  report_file,
  created_at
from vw_executive_report_register_latest
limit 10;
SQL

echo
echo "=== 5. Required Day 27 files ==="
ls -lh \
  create-executive-review-cycle.sh \
  generate-executive-scorecards.sh \
  generate-sla-scorecards.sh \
  generate-management-decisions.sh \
  management-decision-action.sh \
  ensure-day27-executive-views.sh \
  generate-executive-management-pack.sh \
  executive-report-action.sh \
  executive-management-runner.sh \
  executive-management-runner-locked.sh \
  grafana-dashboards/day27-executive-management-pack-dashboard.json

echo
echo "=== 6. Cron ==="
crontab -l | grep executive-management-runner || true

echo
echo "=== 7. Latest executive management reports ==="
ls -lh reports/executive-management 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 27 RESULT"
echo "============================================================"
echo "PASS: Day 27 executive management pack, SLA scorecards, and monthly review automation created."
echo "Review management decisions and approve executive report before formal submission."
echo "============================================================"
