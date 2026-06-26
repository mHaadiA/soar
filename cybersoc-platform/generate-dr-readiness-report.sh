#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/dr"
OUT="$OUT_DIR/day28-dr-readiness-resilience-$TS.md"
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
  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

./generate-dr-resilience-scorecard.sh >/tmp/day28-dr-score.out 2>&1 || true
./generate-dr-actions.sh >/tmp/day28-dr-actions.out 2>&1 || true
./ensure-day28-dr-views.sh >/tmp/day28-dr-views.out 2>&1

{
  echo "# CyberSOC Day 28 DR Readiness and Resilience Report"
  echo
  echo "**Generated:** $(date)"
  echo
  echo "## 1. DR Resilience Score"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "DR score query failed." >> "$OUT"
select * from vw_day28_dr_resilience_score;
SQL

{
  echo
  echo "## 2. Latest Restore Drill"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Latest drill query failed." >> "$OUT"
select
  id,
  drill_name,
  drill_status,
  started_at,
  completed_at,
  rto_target_minutes,
  rpo_target_minutes,
  measured_rto_minutes,
  measured_rpo_minutes,
  result_status,
  evidence_file,
  summary
from vw_dr_latest_drill;
SQL

{
  echo
  echo "## 3. Latest Backup Restore Test"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Backup restore query failed." >> "$OUT"
select
  id,
  backup_dir,
  backup_file,
  backup_size_bytes,
  backup_created_at,
  checksum_status,
  restore_database,
  restore_duration_seconds,
  restore_status,
  validation_status,
  validation_summary,
  evidence_file
from vw_backup_restore_latest;
SQL

{
  echo
  echo "## 4. DR Drill History"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "DR history query failed." >> "$OUT"
select
  id,
  started_at,
  completed_at,
  measured_rto_minutes,
  measured_rpo_minutes,
  result_status,
  checksum_status,
  restore_status,
  validation_status,
  restore_duration_seconds
from vw_dr_drill_history
limit 20;
SQL

{
  echo
  echo "## 5. DR Action Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "DR actions query failed." >> "$OUT"
select
  id,
  action_area,
  action_title,
  severity,
  owner_team,
  action_status,
  target_date,
  timeline_status,
  recommendation
from vw_dr_action_queue;
SQL

{
  echo
  echo "## 6. Recommended Management Actions"
  echo
  echo "- Confirm backup schedule and retention policy."
  echo "- Review restore drill evidence and approve DR readiness."
  echo "- Confirm RTO/RPO targets are realistic for CyberSOC operations."
  echo "- Address any open DR action items."
  echo "- Repeat restore drill monthly or after major platform changes."
} >> "$OUT"

echo "DR readiness report generated: $OUT"
ls -lh "$OUT"
