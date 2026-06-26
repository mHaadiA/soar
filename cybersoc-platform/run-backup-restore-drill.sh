#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
DRILL_ID="DRILL-RESTORE-$(date +%Y%m%d-%H%M%S)"
RESTORE_DB="cybersoc_restore_drill_$(date +%Y%m%d_%H%M%S)"
OUT_DIR="reports/dr"
OUT="$OUT_DIR/backup-restore-drill-$TS.md"

mkdir -p "$OUT_DIR"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

run_psql_prod() {
  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

run_psql_postgres() {
  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d postgres -P pager=off'
}

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

echo "============================================================"
echo "CyberSOC Safe Backup Restore Drill"
echo "Drill ID: $DRILL_ID"
echo "Temporary restore DB: $RESTORE_DB"
echo "============================================================"

./find-latest-production-backup.sh >/tmp/day28-backup-discovery.out

BACKUP_FILE="$(cat /tmp/cybersoc-latest-backup-file.txt)"
BACKUP_DIR="$(cat /tmp/cybersoc-latest-backup-dir.txt)"
BACKUP_BASENAME="$(basename "$BACKUP_FILE")"
BACKUP_SIZE="$(stat -c%s "$BACKUP_FILE")"
BACKUP_EPOCH="$(stat -c%Y "$BACKUP_FILE")"
BACKUP_CREATED="$(date -d "@$BACKUP_EPOCH" --iso-8601=seconds)"
CHECKSUM_FILE=""

if [ -f "$BACKUP_DIR/SHA256SUMS" ]; then
  CHECKSUM_FILE="$BACKUP_DIR/SHA256SUMS"
elif [ -f "$BACKUP_DIR/sha256sums.txt" ]; then
  CHECKSUM_FILE="$BACKUP_DIR/sha256sums.txt"
elif [ -f "$BACKUP_DIR/checksums.sha256" ]; then
  CHECKSUM_FILE="$BACKUP_DIR/checksums.sha256"
fi

SAFE_BACKUP_DIR="$(sql_escape "$BACKUP_DIR")"
SAFE_BACKUP_FILE="$(sql_escape "$BACKUP_FILE")"
SAFE_CHECKSUM_FILE="$(sql_escape "$CHECKSUM_FILE")"
SAFE_OUT="$(sql_escape "$OUT")"

{
  echo "# CyberSOC Backup Restore Drill Evidence"
  echo
  echo "**Generated:** $(date)"
  echo "**Drill ID:** $DRILL_ID"
  echo "**Temporary restore database:** $RESTORE_DB"
  echo "**Backup directory:** $BACKUP_DIR"
  echo "**Backup file:** $BACKUP_FILE"
  echo "**Backup size bytes:** $BACKUP_SIZE"
  echo "**Backup created:** $BACKUP_CREATED"
  echo
} > "$OUT"

echo
echo "=== 1. Register drill ==="

run_psql_prod <<SQL
insert into soc_dr_drills (
  id,
  drill_name,
  drill_type,
  drill_status,
  started_at,
  rto_target_minutes,
  rpo_target_minutes,
  result_status,
  evidence_file,
  summary,
  created_at,
  updated_at
)
values (
  '$DRILL_ID',
  'CyberSOC safe backup restore drill',
  'backup_restore',
  'running',
  now(),
  240,
  1440,
  'running',
  '$SAFE_OUT',
  'Safe restore drill started.',
  now(),
  now()
)
on conflict (id) do nothing;

insert into soc_backup_restore_tests (
  id,
  drill_id,
  backup_dir,
  backup_file,
  backup_size_bytes,
  backup_created_at,
  checksum_file,
  checksum_status,
  restore_database,
  restore_started_at,
  restore_status,
  validation_status,
  evidence_file,
  created_at,
  updated_at
)
values (
  'RESTORE-TEST-' || md5('$DRILL_ID'),
  '$DRILL_ID',
  '$SAFE_BACKUP_DIR',
  '$SAFE_BACKUP_FILE',
  $BACKUP_SIZE,
  '$BACKUP_CREATED',
  nullif('$SAFE_CHECKSUM_FILE',''),
  'not_checked',
  '$RESTORE_DB',
  now(),
  'running',
  'not_run',
  '$SAFE_OUT',
  now(),
  now()
)
on conflict (id) do nothing;
SQL

echo
echo "=== 2. Check checksum if available ==="

CHECKSUM_STATUS="not_available"

if [ -n "$CHECKSUM_FILE" ]; then
  (
    cd "$BACKUP_DIR"
    if sha256sum -c "$(basename "$CHECKSUM_FILE")" > /tmp/day28-sha256.out 2>&1; then
      CHECKSUM_STATUS="passed"
    else
      CHECKSUM_STATUS="failed"
    fi
  )
else
  echo "No checksum file found." > /tmp/day28-sha256.out
fi

cat /tmp/day28-sha256.out | tee -a "$OUT"

run_psql_prod <<SQL
update soc_backup_restore_tests
set
  checksum_status = '$CHECKSUM_STATUS',
  updated_at = now()
where drill_id = '$DRILL_ID';
SQL

if [ "$CHECKSUM_STATUS" = "failed" ]; then
  echo "ERROR: checksum validation failed. Restore drill will stop."
  run_psql_prod <<SQL
update soc_backup_restore_tests
set restore_status = 'skipped', validation_status = 'failed', validation_summary = 'Checksum failed.', updated_at = now()
where drill_id = '$DRILL_ID';

update soc_dr_drills
set drill_status = 'completed', completed_at = now(), result_status = 'failed', summary = 'Checksum failed.', updated_at = now()
where id = '$DRILL_ID';
SQL
  exit 1
fi

echo
echo "=== 3. Copy backup into PostgreSQL container ==="

docker cp "$BACKUP_FILE" cybersoc-platform-postgres-1:/tmp/day28-restore.dump

echo
echo "=== 4. Create temporary restore database ==="

run_psql_postgres <<SQL
select pg_terminate_backend(pid)
from pg_stat_activity
where datname = '$RESTORE_DB';

drop database if exists "$RESTORE_DB";
create database "$RESTORE_DB";
SQL

RESTORE_START_EPOCH="$(date +%s)"

echo
echo "=== 5. Restore backup into temporary database ==="

set +e
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "'"$RESTORE_DB"'" /tmp/day28-restore.dump' \
  > /tmp/day28-pg-restore.out 2>&1
RESTORE_RC=$?
set -e

RESTORE_END_EPOCH="$(date +%s)"
RESTORE_SECONDS="$((RESTORE_END_EPOCH - RESTORE_START_EPOCH))"

{
  echo
  echo "## pg_restore output"
  echo
  cat /tmp/day28-pg-restore.out
} >> "$OUT"

RESTORE_STATUS="passed"
if [ "$RESTORE_RC" -ne 0 ]; then
  RESTORE_STATUS="failed"
fi

echo "Restore status: $RESTORE_STATUS"
echo "Restore duration seconds: $RESTORE_SECONDS"

echo
echo "=== 6. Validate restored database ==="

VALIDATION_STATUS="not_run"
VALIDATION_SUMMARY=""

if [ "$RESTORE_STATUS" = "passed" ]; then
  set +e
  docker compose \
    -f docker-compose.production.yml \
    -f docker-compose.fix.yml \
    -f docker-compose.grafana.yml \
    -f docker-compose.frontend.yml \
    -f docker-compose.performance.yml \
    -f docker-compose.api-shim.yml \
    -f docker-compose.api-shim-network.yml \
    exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "'"$RESTORE_DB"'" -P pager=off' <<'SQL' \
    > /tmp/day28-restore-validation.out 2>&1
select current_database() as restore_database;

select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'threat_events',
    'alerts',
    'integrations',
    'log_source_register',
    'soc_compliance_controls',
    'soc_dr_drills'
  )
order by table_name;

select 'threat_events' as table_name, count(*) as rows from threat_events
union all
select 'alerts', count(*) from alerts
union all
select 'integrations', count(*) from integrations
union all
select 'log_source_register', count(*) from log_source_register;
SQL
  VALIDATE_RC=$?
  set -e

  cat /tmp/day28-restore-validation.out | tee -a "$OUT"

  if [ "$VALIDATE_RC" -eq 0 ]; then
    VALIDATION_STATUS="passed"
    VALIDATION_SUMMARY="Temporary restore database validated successfully."
  else
    VALIDATION_STATUS="failed"
    VALIDATION_SUMMARY="Temporary restore database validation failed."
  fi
else
  VALIDATION_STATUS="failed"
  VALIDATION_SUMMARY="Restore failed; validation skipped."
fi

echo
echo "=== 7. Drop temporary restore database ==="

run_psql_postgres <<SQL
select pg_terminate_backend(pid)
from pg_stat_activity
where datname = '$RESTORE_DB';

drop database if exists "$RESTORE_DB";
SQL

RPO_MINUTES="$(python3 - <<PY
import time
backup_epoch = int("$BACKUP_EPOCH")
print(round((time.time() - backup_epoch) / 60, 2))
PY
)"

RTO_MINUTES="$(python3 - <<PY
print(round($RESTORE_SECONDS / 60, 2))
PY
)"

FINAL_RESULT="passed"
if [ "$RESTORE_STATUS" != "passed" ] || [ "$VALIDATION_STATUS" != "passed" ]; then
  FINAL_RESULT="failed"
fi

echo
echo "=== 8. Record final result ==="

run_psql_prod <<SQL
update soc_backup_restore_tests
set
  restore_completed_at = now(),
  restore_duration_seconds = $RESTORE_SECONDS,
  restore_status = '$RESTORE_STATUS',
  validation_status = '$VALIDATION_STATUS',
  validation_summary = '$VALIDATION_SUMMARY',
  updated_at = now()
where drill_id = '$DRILL_ID';

update soc_dr_drills
set
  drill_status = 'completed',
  completed_at = now(),
  measured_rto_minutes = $RTO_MINUTES,
  measured_rpo_minutes = $RPO_MINUTES,
  result_status = '$FINAL_RESULT',
  summary = 'Restore status=$RESTORE_STATUS, validation status=$VALIDATION_STATUS, RTO minutes=$RTO_MINUTES, RPO minutes=$RPO_MINUTES',
  updated_at = now()
where id = '$DRILL_ID';

insert into soc_dr_evidence (
  id,
  drill_id,
  evidence_type,
  evidence_file,
  evidence_summary,
  collected_by,
  collected_at
)
values (
  'DR-EVID-' || md5('$DRILL_ID-$SAFE_OUT'),
  '$DRILL_ID',
  'backup_restore_drill',
  '$SAFE_OUT',
  'Safe backup restore drill evidence generated.',
  'SOC Automation',
  now()
)
on conflict (id) do nothing;

select id, drill_name, result_status, measured_rto_minutes, measured_rpo_minutes, evidence_file
from soc_dr_drills
where id = '$DRILL_ID';

select id, restore_status, validation_status, restore_duration_seconds, checksum_status
from soc_backup_restore_tests
where drill_id = '$DRILL_ID';
SQL

{
  echo
  echo "## Final Result"
  echo
  echo "- Restore status: $RESTORE_STATUS"
  echo "- Validation status: $VALIDATION_STATUS"
  echo "- Final result: $FINAL_RESULT"
  echo "- Measured RTO minutes: $RTO_MINUTES"
  echo "- Measured RPO minutes: $RPO_MINUTES"
} >> "$OUT"

echo
echo "Restore drill evidence generated: $OUT"
ls -lh "$OUT"

if [ "$FINAL_RESULT" != "passed" ]; then
  exit 1
fi
