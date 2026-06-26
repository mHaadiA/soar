#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 23 Source Expansion and Endpoint Rollout Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day23-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Run rollout jobs ==="
./sync-rollout-log-sources.sh
./validate-rollout-wave.sh WAVE-01-CRITICAL-NETWORK

echo
echo "=== 3. Day 23 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day23_rollout_score;

select
  id,
  wave_name,
  wave_type,
  owner_team,
  priority,
  total_items,
  validated_items,
  accepted_items,
  overdue_items,
  calculated_status
from vw_rollout_wave_status;

select
  id,
  wave_id,
  item_name,
  item_type,
  source_ip,
  hostname,
  onboarding_status,
  validation_status,
  acceptance_status,
  events_24h,
  parsed_events_24h,
  last_seen,
  rollout_status
from vw_rollout_item_detail
order by wave_id, item_name;

select
  item_id,
  item_name,
  evidence_file,
  collected_at
from vw_rollout_evidence_latest
limit 20;

select
  wave_id,
  item_name,
  blocker_title,
  severity,
  blocker_status,
  due_date,
  blocker_timeline_status
from vw_rollout_blocker_queue
limit 20;
SQL

echo
echo "=== 4. Required Day 23 files ==="
ls -lh \
  sync-rollout-log-sources.sh \
  import-rollout-items-csv.sh \
  validate-rollout-wave.sh \
  rollout-action.sh \
  collect-rollout-evidence.sh \
  rollout-runner.sh \
  rollout-runner-locked.sh \
  imports/rollout/rollout-items-template.csv \
  grafana-dashboards/day23-source-expansion-rollout-dashboard.json

echo
echo "=== 5. Cron ==="
crontab -l | grep rollout-runner || true

echo
echo "============================================================"
echo "DAY 23 RESULT"
echo "============================================================"
echo "PASS: Day 23 source expansion and endpoint rollout framework created."
echo "Next: import real rollout items, validate each wave, collect evidence, and mark accepted only after live data is confirmed."
echo "============================================================"
