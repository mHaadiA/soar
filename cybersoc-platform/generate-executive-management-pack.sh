#!/usr/bin/env bash
set -e

TITLE="${1:-CyberSOC Executive Management Pack}"

cd /home/sajjad/cybersoc-platform

CYCLE_ID="EXEC-REVIEW-$(date +%Y%m)"
TS=$(date +%F-%H%M%S)
OUT_DIR="reports/executive-management"
OUT="$OUT_DIR/executive-management-pack-$TS.md"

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

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_TITLE=$(sql_escape "$TITLE")
SAFE_OUT=$(sql_escape "$OUT")

./create-executive-review-cycle.sh "$TITLE" >/tmp/day27-cycle.log 2>&1
./capture-soc-kpi-snapshot.sh >/tmp/day27-kpi.log 2>&1 || true
./update-soc-sla-monitoring.sh >/tmp/day27-sla-update.log 2>&1 || true
./generate-executive-scorecards.sh "$CYCLE_ID" >/tmp/day27-scorecard.log 2>&1
./generate-sla-scorecards.sh "$CYCLE_ID" >/tmp/day27-sla-scorecard.log 2>&1 || true
./generate-management-decisions.sh "$CYCLE_ID" >/tmp/day27-decisions.log 2>&1 || true
./ensure-day27-executive-views.sh >/tmp/day27-views.log 2>&1

{
  echo "# $TITLE"
  echo
  echo "**Generated:** $(date)"
  echo "**Review Cycle:** $CYCLE_ID"
  echo "**Audience:** CIO / CISO / Board / Senior Management"
  echo
  echo "## 1. Executive Summary"
  echo
  echo "CyberSOC is operating with integrated telemetry, detection engineering, parser quality tracking, compliance evidence automation, governance cadence, and regulator-ready reporting. This pack highlights operational status, risks, SLA posture, and management decisions required."
  echo
  echo "## 2. Executive Scorecard"
} > "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Executive scorecard query failed." >> "$OUT"
select
  scorecard_area,
  metric_name,
  metric_value,
  metric_unit,
  target_value,
  score_status,
  executive_commentary
from vw_executive_scorecard_latest;
SQL

{
  echo
  echo "## 3. SLA Scorecard"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SLA scorecard query failed." >> "$OUT"
select
  sla_area,
  total_items,
  within_sla,
  due_soon,
  breached,
  closed_items,
  sla_attainment_percent,
  risk_status,
  owner_team
from vw_sla_scorecard_latest;
SQL

{
  echo
  echo "## 4. SOC Operational KPIs"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "SOC KPI query failed." >> "$OUT"
select * from vw_day21_steady_state_score;
SQL

{
  echo
  echo "## 5. Compliance and Audit Status"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Compliance query failed." >> "$OUT"
select * from vw_day26_compliance_score;

select
  control_ref,
  gap_title,
  severity,
  owner_team,
  target_date,
  gap_status,
  timeline_status
from vw_compliance_gap_queue;
SQL

{
  echo
  echo "## 6. Detection Engineering and Data Quality"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Detection/data quality query failed." >> "$OUT"
select * from vw_day24_detection_qa_score;
select * from vw_day25_data_quality_score;
SQL

{
  echo
  echo "## 7. Source Expansion and Endpoint Rollout"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Rollout query failed." >> "$OUT"
select * from vw_day23_rollout_score;

select
  id,
  wave_name,
  wave_type,
  total_items,
  validated_items,
  accepted_items,
  overdue_items,
  calculated_status
from vw_rollout_wave_status;
SQL

{
  echo
  echo "## 8. Governance, Signoffs, and Decisions"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Governance query failed." >> "$OUT"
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

select
  decision_area,
  decision_title,
  decision_owner,
  target_date,
  decision_status,
  timeline_status
from vw_management_decision_queue;
SQL

{
  echo
  echo "## 9. Management Decisions Required"
  echo
  echo "- Approve owner action plans for open compliance gaps."
  echo "- Prioritize parser and detection QA remediation if scorecards show attention."
  echo "- Confirm stale log source remediation plan."
  echo "- Confirm vulnerability scanner, MISP feed, and endpoint rollout timeline."
  echo "- Confirm SOAR remains export-only unless enforcement is formally approved."
  echo
  echo "## 10. Recommended Next Review"
  echo
  echo "Conduct weekly SOC operations review and monthly executive review using this pack as baseline evidence."
} >> "$OUT"

run_psql <<SQL
update soc_executive_review_cycles
set
  report_file = '$SAFE_OUT',
  summary = 'Executive management pack generated.',
  updated_at = now()
where id = '$CYCLE_ID';

insert into soc_executive_report_register (
  id,
  review_cycle_id,
  report_title,
  report_type,
  report_file,
  report_status,
  prepared_by,
  notes,
  created_at,
  updated_at
)
values (
  'EXEC-REPORT-' || md5('$SAFE_OUT'),
  '$CYCLE_ID',
  '$SAFE_TITLE',
  'management_pack',
  '$SAFE_OUT',
  'draft',
  'SOC Automation',
  'Executive management pack generated.',
  now(),
  now()
)
on conflict (id) do nothing;

select id, review_cycle_id, report_title, report_file, report_status
from soc_executive_report_register
order by created_at desc
limit 5;
SQL

echo
echo "Executive management pack generated: $OUT"
ls -lh "$OUT"
