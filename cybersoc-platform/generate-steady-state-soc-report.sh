#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/steady-state"
OUT="$OUT_DIR/steady-state-soc-report-$TS.md"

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
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

./capture-soc-kpi-snapshot.sh >/tmp/day21-kpi.out 2>&1 || true
./update-soc-sla-monitoring.sh >/tmp/day21-sla.out 2>&1 || true
./create-daily-operations-log.sh "Daily Operations" "SOC Analyst" >/tmp/day21-ops.out 2>&1 || true

{
  echo "# CyberSOC Steady-State SOC Operations Report"
  echo
  echo "**Generated:** $(date)"
  echo
  echo "## 1. Current KPI Snapshot"
  echo
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "KPI query skipped." >> "$OUT"
select * from vw_day21_steady_state_score;
SQL

{
  echo
  echo "## 2. SLA Summary"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SLA summary query skipped." >> "$OUT"
select * from vw_sla_summary;
SQL

{
  echo
  echo "## 3. SLA Queue"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SLA queue query skipped." >> "$OUT"
select
  sla_area,
  item_id,
  item_title,
  priority,
  severity,
  owner_name,
  sla_status,
  escalation_required,
  due_at,
  due_date
from vw_sla_monitoring_queue
limit 50;
SQL

{
  echo
  echo "## 4. Log Source Ingestion Health"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Ingestion query skipped." >> "$OUT"
select
  source_name,
  source_ip,
  source_type,
  events_24h,
  parsed_events_24h,
  latest_event_seen,
  ingestion_status
from vw_log_source_ingestion_health
order by criticality, source_name;
SQL

{
  echo
  echo "## 5. Continuous Improvement Queue"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "CI queue query skipped." >> "$OUT"
select
  id,
  improvement_area,
  finding_title,
  priority,
  owner_team,
  status,
  target_date,
  timeline_status
from vw_continuous_improvement_queue
limit 50;
SQL

{
  echo
  echo "## 6. Recommended Daily Actions"
  echo
  echo "- Review breached and due-soon SLA items."
  echo "- Validate active/stale log sources."
  echo "- Review high/critical alerts and open incidents."
  echo "- Review critical vulnerabilities and overdue remediation tasks."
  echo "- Review SOAR and tuning queues."
  echo "- Update shift handover and pilot evidence."
} >> "$OUT"

echo "Steady-state SOC report generated: $OUT"
ls -lh "$OUT"
