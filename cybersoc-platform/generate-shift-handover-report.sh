#!/usr/bin/env bash
set -e

SHIFT_NAME="${1:-Day Shift}"
ANALYST_NAME="${2:-SOC Analyst}"

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/handover"
OUT="$OUT_DIR/shift-handover-$TS.md"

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

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_SHIFT_NAME=$(sql_escape "$SHIFT_NAME")
SAFE_ANALYST_NAME=$(sql_escape "$ANALYST_NAME")
SAFE_OUT=$(sql_escape "$OUT")

{
  echo "# CyberSOC Shift Handover Report"
  echo
  echo "**Generated:** $(date)"
  echo "**Shift:** $SHIFT_NAME"
  echo "**Analyst:** $ANALYST_NAME"
  echo
  echo "## 1. API Health"
  echo
} > "$OUT"

for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/shift-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" >> "$OUT" 2>&1 || true
done

{
  echo
  echo "## 2. Log Source Ingestion Health"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Log source ingestion query skipped." >> "$OUT"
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
  echo "## 3. Critical and High Alerts"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Critical/high alert query skipped." >> "$OUT"
select
  created_at,
  rule_id,
  title,
  severity,
  source,
  status,
  left(description, 250) as description
from alerts
where severity in ('critical','high')
order by created_at desc
limit 30;
SQL

{
  echo
  echo "## 4. Open Incidents"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Open incidents query skipped." >> "$OUT"
select *
from incidents
where status not in ('closed','resolved')
order by created_at desc
limit 30;
SQL

{
  echo
  echo "## 5. Threat Intelligence Matches"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Threat intelligence query skipped." >> "$OUT"
select
  indicator_type,
  indicator_value,
  source_name,
  severity,
  confidence,
  total_matches,
  matches_24h,
  last_match
from vw_ioc_match_summary
order by matches_24h desc, total_matches desc
limit 20;
SQL

{
  echo
  echo "## 6. SOAR Pending Review"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SOAR pending review query skipped." >> "$OUT"
select
  id,
  recommendation_type,
  target_control,
  indicator_type,
  indicator_value,
  severity,
  confidence,
  status
from vw_soar_recommendation_queue
where status = 'pending_review'
limit 30;
SQL

{
  echo
  echo "## 7. Vulnerability Critical Queue"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Vulnerability queue query skipped." >> "$OUT"
select
  hostname,
  ip_address,
  cve_id,
  title,
  severity,
  cvss_score,
  risk_score,
  due_date,
  remediation_sla_status
from vw_critical_vulnerability_queue
limit 20;
SQL

{
  echo
  echo "## 8. Tuning Candidates"
  echo
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Tuning candidate query skipped." >> "$OUT"
select
  id,
  rule_id,
  alert_title,
  severity,
  source,
  candidate_type,
  alert_count_24h,
  status
from vw_tuning_candidate_queue
where status = 'pending_review'
limit 20;
SQL

{
  echo
  echo "## 9. Next Shift Actions"
  echo
  echo "- Review any stale critical log sources."
  echo "- Investigate critical/high alerts."
  echo "- Escalate confirmed incidents."
  echo "- Review pending SOAR recommendations."
  echo "- Review tuning candidates before enabling suppressions."
  echo "- Continue pilot onboarding evidence collection."
  echo
} >> "$OUT"

run_psql <<SQL
insert into soc_shift_execution_log (
  id,
  shift_date,
  shift_name,
  analyst_name,
  checklist_id,
  execution_status,
  evidence,
  notes,
  completed_at,
  created_at,
  updated_at
)
values (
  'SHIFTLOG-' || md5('$SAFE_OUT'),
  current_date,
  '$SAFE_SHIFT_NAME',
  '$SAFE_ANALYST_NAME',
  'SHIFT-010',
  'completed',
  '$SAFE_OUT',
  'Shift handover report generated.',
  now(),
  now(),
  now()
)
on conflict (id) do nothing;

select
  id,
  shift_date,
  shift_name,
  analyst_name,
  execution_status,
  evidence,
  completed_at
from soc_shift_execution_log
order by created_at desc
limit 5;
SQL

echo
echo "Shift handover report generated: $OUT"
ls -lh "$OUT"
