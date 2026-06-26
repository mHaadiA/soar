#!/usr/bin/env bash
set -e

FRAMEWORK="${1:-SOC Governance}"
COLLECTED_BY="${2:-SOC}"

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/audit-evidence"
OUT="$OUT_DIR/audit-evidence-pack-$TS.md"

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

SAFE_FRAMEWORK=$(sql_escape "$FRAMEWORK")
SAFE_COLLECTED_BY=$(sql_escape "$COLLECTED_BY")
SAFE_OUT=$(sql_escape "$OUT")

{
  echo "# CyberSOC Audit Evidence Pack"
  echo
  echo "**Generated:** $(date)"
  echo "**Framework / Review:** $FRAMEWORK"
  echo "**Collected by:** $COLLECTED_BY"
  echo
  echo "## 1. Executive SOC KPIs"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Executive KPI query skipped." >> "$OUT"
select * from vw_executive_soc_kpis;
SQL

{
  echo
  echo "## 2. SOC Maturity Scorecard"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Maturity query skipped." >> "$OUT"
select
  domain_name,
  current_score,
  target_score,
  achievement_percent,
  maturity_level,
  owner_name,
  improvement_actions
from vw_soc_maturity_scorecard;
SQL

{
  echo
  echo "## 3. Compliance Mapping"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Compliance query skipped." >> "$OUT"
select
  framework_name,
  control_id,
  control_title,
  implementation_status,
  responsible_team,
  gap_summary,
  remediation_plan
from vw_compliance_control_detail;
SQL

{
  echo
  echo "## 4. Log Source Ingestion Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Log source query skipped." >> "$OUT"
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
from vw_log_source_ingestion_health;
SQL

{
  echo
  echo "## 5. Incident / SLA Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SLA query skipped." >> "$OUT"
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
limit 100;
SQL

{
  echo
  echo "## 6. Vulnerability Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Vulnerability query skipped." >> "$OUT"
select * from vw_vulnerability_kpis;
SQL

{
  echo
  echo "## 7. Threat Intelligence Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "TI query skipped." >> "$OUT"
select * from vw_ti_kpis;
SQL

{
  echo
  echo "## 8. SOAR Evidence"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SOAR query skipped." >> "$OUT"
select * from vw_soar_kpis;
SQL

{
  echo
  echo "## 9. Management Signoffs"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Signoff query skipped." >> "$OUT"
select
  id,
  signoff_area,
  signoff_item,
  required_by_role,
  signoff_status,
  signed_off_by,
  signed_off_at,
  due_date
from vw_management_signoff_queue;
SQL

run_psql <<SQL
insert into soc_audit_evidence_register (
  id,
  evidence_area,
  evidence_title,
  framework_name,
  control_reference,
  evidence_file,
  evidence_summary,
  collected_by,
  collection_date,
  retention_until,
  status,
  created_at,
  updated_at
)
values (
  'AUD-EVID-' || md5('$SAFE_OUT'),
  'governance',
  'CyberSOC audit evidence pack',
  '$SAFE_FRAMEWORK',
  'SOC-GOVERNANCE',
  '$SAFE_OUT',
  'Audit evidence pack generated from CyberSOC operational views.',
  '$SAFE_COLLECTED_BY',
  current_date,
  current_date + 365,
  'collected',
  now(),
  now()
)
on conflict (id) do nothing;

select id, evidence_area, evidence_title, framework_name, evidence_file, collection_date, status
from soc_audit_evidence_register
order by created_at desc
limit 5;
SQL

echo
echo "Audit evidence pack generated: $OUT"
ls -lh "$OUT"
