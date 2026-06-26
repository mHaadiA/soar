#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 19 Alert Tuning and Operational Acceptance Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day19-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run alert noise analysis ==="
./analyze-alert-noise.sh

echo
echo "=== 3. Day 19 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day19_tuning_kpis;

select
  id,
  rule_id,
  alert_title,
  severity,
  source,
  candidate_type,
  alert_count_24h,
  alert_count_7d,
  status
from vw_tuning_candidate_queue
limit 20;

select
  rule_id,
  rule_name,
  severity,
  alerts_24h,
  alerts_7d,
  noise_score,
  noise_band,
  tuning_status
from vw_detection_rule_performance
limit 20;

select
  id,
  acceptance_area,
  acceptance_item,
  current_state,
  acceptance_status,
  owner_team,
  signed_off_by
from vw_operational_acceptance_detail;
SQL

echo
echo "=== 4. Generate report ==="
./generate-day19-tuning-report.sh >/tmp/day19-report.out
tail -5 /tmp/day19-report.out

echo
echo "=== 5. Required files ==="
ls -lh \
  analyze-alert-noise.sh \
  tuning-action.sh \
  operational-acceptance-action.sh \
  alert-tuning-runner.sh \
  alert-tuning-runner-locked.sh \
  generate-day19-tuning-report.sh \
  grafana-dashboards/alert-tuning-operational-acceptance-dashboard.json

echo
echo "=== 6. Cron ==="
crontab -l | grep alert-tuning-runner || true

echo
echo "============================================================"
echo "DAY 19 RESULT"
echo "============================================================"
echo "PASS: Day 19 alert tuning and operational acceptance framework created."
echo "Review tuning candidates before enabling any suppression."
echo "============================================================"
