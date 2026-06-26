#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 28 Backup Restore Drill and DR Resilience Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day28-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Discover latest backup ==="
./find-latest-production-backup.sh

echo
echo "=== 3. Run safe restore drill ==="
./run-backup-restore-drill.sh

echo
echo "=== 4. Generate DR scorecard, actions, and report ==="
./generate-dr-resilience-scorecard.sh
./generate-dr-actions.sh
./ensure-day28-dr-views.sh
./generate-dr-readiness-report.sh >/tmp/day28-dr-report.out
tail -5 /tmp/day28-dr-report.out

echo
echo "=== 5. Day 28 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day28_dr_resilience_score;

select
  id,
  drill_name,
  started_at,
  completed_at,
  measured_rto_minutes,
  measured_rpo_minutes,
  result_status,
  evidence_file
from vw_dr_latest_drill;

select
  id,
  backup_file,
  backup_size_bytes,
  checksum_status,
  restore_status,
  validation_status,
  restore_duration_seconds,
  validation_summary
from vw_backup_restore_latest;

select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  target_date,
  timeline_status
from vw_dr_action_queue;
SQL

echo
echo "=== 6. Required Day 28 files ==="
ls -lh \
  find-latest-production-backup.sh \
  run-backup-restore-drill.sh \
  generate-dr-resilience-scorecard.sh \
  generate-dr-actions.sh \
  ensure-day28-dr-views.sh \
  generate-dr-readiness-report.sh \
  dr-action.sh \
  dr-resilience-runner.sh \
  dr-resilience-runner-locked.sh \
  grafana-dashboards/day28-dr-resilience-dashboard.json

echo
echo "=== 7. Cron ==="
crontab -l | grep dr-resilience-runner || true

echo
echo "=== 8. Latest DR reports ==="
ls -lh reports/dr 2>/dev/null | tail -10 || true

echo
echo "============================================================"
echo "DAY 28 RESULT"
echo "============================================================"
echo "PASS: Day 28 backup restore drill, DR evidence, RTO/RPO tracking, and resilience scorecard created."
echo "Review DR action queue and approve restore evidence before formal DR acceptance."
echo "============================================================"
