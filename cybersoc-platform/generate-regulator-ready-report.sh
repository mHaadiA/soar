#!/usr/bin/env bash
set -e

REPORT_TITLE="${1:-CyberSOC Regulator-Ready Security Operations Report}"

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/regulator"
OUT="$OUT_DIR/regulator-ready-report-$TS.md"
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

SAFE_TITLE=$(sql_escape "$REPORT_TITLE")
SAFE_OUT=$(sql_escape "$OUT")

./collect-compliance-evidence.sh >/tmp/day26-evidence.log 2>&1 || true
./generate-compliance-gaps.sh >/tmp/day26-gaps.log 2>&1 || true

{
  echo "# $REPORT_TITLE"
  echo
  echo "**Generated:** $(date)"
  echo "**Period Start:** $(date -d '30 days ago' +%F 2>/dev/null || date +%F)"
  echo "**Period End:** $(date +%F)"
  echo
  echo "## 1. Executive Summary"
  echo
  echo "This report summarizes CyberSOC operational readiness, compliance evidence, governance status, monitoring coverage, detection QA, parser quality, and key gaps requiring management attention."
  echo
  echo "## 2. Compliance Score"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Compliance score query skipped." >> "$OUT"
select * from vw_day26_compliance_score;
SQL

{
  echo
  echo "## 3. Control Implementation Detail"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Control detail query skipped." >> "$OUT"
select
  framework_name,
  control_id,
  control_title,
  control_domain,
  implementation_status,
  responsible_team,
  evidence_frequency,
  risk_level,
  open_gaps
from vw_compliance_control_detail_day26;
SQL

{
  echo
  echo "## 4. Platform and SOC Operations KPIs"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SOC KPI query skipped." >> "$OUT"
select * from vw_day21_steady_state_score;
SQL

{
  echo
  echo "## 5. Log Source and Ingestion Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Ingestion query skipped." >> "$OUT"
select
  source_name,
  source_ip,
  source_type,
  parser_status,
  onboarding_status,
  events_24h,
  parsed_events_24h,
  latest_event_seen,
  ingestion_status
from vw_log_source_ingestion_health
order by criticality, source_name;
SQL

{
  echo
  echo "## 6. Data Quality and Parser Status"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Data quality query skipped." >> "$OUT"
select * from vw_day25_data_quality_score;
SQL

{
  echo
  echo "## 7. Detection QA and MITRE Coverage"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Detection QA query skipped." >> "$OUT"
select * from vw_day24_detection_qa_score;
SQL

{
  echo
  echo "## 8. Threat Intelligence and IOC Lifecycle"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "TI query skipped." >> "$OUT"
select * from vw_ti_kpis;
SQL

{
  echo
  echo "## 9. SOAR Governance"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SOAR query skipped." >> "$OUT"
select * from vw_soar_kpis;
SQL

{
  echo
  echo "## 10. Vulnerability and Exposure Risk"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Vulnerability query skipped." >> "$OUT"
select * from vw_vulnerability_kpis;
SQL

{
  echo
  echo "## 11. Governance and Signoff Status"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Governance query skipped." >> "$OUT"
select * from vw_phase22_governance_score;

select
  id,
  signoff_area,
  signoff_item,
  required_by_role,
  signoff_status,
  due_date,
  signoff_lifecycle
from vw_management_signoff_queue;
SQL

{
  echo
  echo "## 12. Compliance Gap Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Gap query skipped." >> "$OUT"
select
  control_ref,
  gap_title,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  timeline_status
from vw_compliance_gap_queue;
SQL

{
  echo
  echo "## 13. Audit Evidence Collection"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Evidence run query skipped." >> "$OUT"
select * from vw_compliance_evidence_latest_runs limit 5;
SQL

{
  echo
  echo "## 14. Management Decisions Required"
  echo
  echo "- Review and close open compliance gaps."
  echo "- Complete pending management signoffs."
  echo "- Confirm SOAR remains export-only unless enforcement is formally approved."
  echo "- Confirm vulnerability scanner and MISP feed integration timeline."
  echo "- Confirm retention policy and evidence retention period."
} >> "$OUT"

REPORT_ID="REG-REPORT-$(date +%Y%m%d-%H%M%S)"
SAFE_REPORT_ID=$(sql_escape "$REPORT_ID")

run_psql <<SQL
insert into soc_regulator_reports (
  id,
  report_title,
  report_type,
  report_period_start,
  report_period_end,
  report_file,
  report_status,
  prepared_by,
  notes,
  created_at,
  updated_at
)
values (
  '$SAFE_REPORT_ID',
  '$SAFE_TITLE',
  'regulator_ready',
  current_date - 30,
  current_date,
  '$SAFE_OUT',
  'draft',
  'SOC Automation',
  'Regulator-ready CyberSOC report generated.',
  now(),
  now()
)
on conflict (id) do nothing;

select id, report_title, report_file, report_status, report_period_start, report_period_end
from soc_regulator_reports
order by created_at desc
limit 5;
SQL

echo
echo "Regulator-ready report generated: $OUT"
ls -lh "$OUT"
