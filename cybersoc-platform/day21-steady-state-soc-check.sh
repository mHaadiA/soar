#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 21 Steady-State SOC Operations Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day21-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run steady-state jobs ==="
./capture-soc-kpi-snapshot.sh
./update-soc-sla-monitoring.sh
./create-daily-operations-log.sh "Day 21 Validation" "SOC Analyst"
./generate-steady-state-soc-report.sh >/tmp/day21-report.out
tail -5 /tmp/day21-report.out

echo
echo "=== 3. Day 21 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day21_steady_state_score;

select
  sla_area,
  sla_status,
  escalation_required,
  items
from vw_sla_summary;

select
  operation_date,
  shift_name,
  analyst_name,
  health_status,
  ingestion_status,
  alert_review_status,
  incident_review_status,
  updated_at
from vw_daily_operations_summary
limit 10;

select
  id,
  improvement_area,
  finding_title,
  priority,
  owner_team,
  status,
  target_date,
  timeline_status
from vw_continuous_improvement_queue;
SQL

echo
echo "=== 4. Required Day 21 files ==="
ls -lh \
  capture-soc-kpi-snapshot.sh \
  update-soc-sla-monitoring.sh \
  create-daily-operations-log.sh \
  generate-steady-state-soc-report.sh \
  steady-state-soc-runner.sh \
  steady-state-soc-runner-locked.sh \
  grafana-dashboards/day21-steady-state-soc-operations-dashboard.json

echo
echo "=== 5. Cron ==="
crontab -l | grep -E 'steady-state-soc-runner|generate-steady-state-soc-report' || true

echo
echo "=== 6. Latest steady-state reports ==="
ls -lh reports/steady-state 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 21 RESULT"
echo "============================================================"
echo "PASS: Day 21 steady-state SOC operations framework created."
echo "SOC is now ready for recurring daily operations, SLA review, and continuous improvement tracking."
echo "============================================================"
