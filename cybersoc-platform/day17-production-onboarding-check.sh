#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 17 Production Onboarding Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day17-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run production onboarding jobs ==="
./production-onboarding-runner.sh

echo
echo "=== 3. Production onboarding status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day17_go_live_score;

select
  id,
  control_area,
  acceptance_item,
  current_status,
  readiness_status,
  owner_name,
  signed_off_by
from vw_go_live_acceptance_detail
order by id;

select
  id,
  onboarding_area,
  item_name,
  priority,
  status,
  target_date,
  timeline_status
from vw_production_onboarding_queue;

select
  source_name,
  source_ip,
  source_type,
  events_24h,
  parsed_events_24h,
  latest_event_seen,
  ingestion_status
from vw_log_source_ingestion_health;
SQL

echo
echo "=== 4. Required Day 17 files ==="
ls -lh \
  update-production-source-health.sh \
  go-live-action.sh \
  production-onboarding-runner.sh \
  production-onboarding-runner-locked.sh \
  grafana-dashboards/production-onboarding-dashboard.json

echo
echo "=== 5. Cron ==="
crontab -l | grep production-onboarding-runner || true

echo
echo "============================================================"
echo "DAY 17 RESULT"
echo "============================================================"
echo "PASS: Day 17 production onboarding framework created."
echo "Review pending go-live items and assign signoffs before formal production acceptance."
echo "============================================================"
