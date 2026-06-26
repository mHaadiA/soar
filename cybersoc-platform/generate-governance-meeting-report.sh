#!/usr/bin/env bash
set -e

CADENCE_ID="${1:-GOV-CAD-001}"
CHAIR_NAME="${2:-SOC Manager}"

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/governance"
OUT="$OUT_DIR/governance-meeting-$CADENCE_ID-$TS.md"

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

SAFE_CADENCE_ID=$(sql_escape "$CADENCE_ID")
SAFE_CHAIR_NAME=$(sql_escape "$CHAIR_NAME")
SAFE_OUT=$(sql_escape "$OUT")

{
  echo "# CyberSOC Governance Meeting Report"
  echo
  echo "**Generated:** $(date)"
  echo "**Cadence ID:** $CADENCE_ID"
  echo "**Chair:** $CHAIR_NAME"
  echo
  echo "## 1. Cadence Details"
} > "$OUT"

run_psql <<SQL >> "$OUT" 2>> "$OUT" || echo "Cadence query skipped." >> "$OUT"
select *
from vw_governance_cadence_status
where id = '$SAFE_CADENCE_ID';
SQL

{
  echo
  echo "## 2. Current SOC KPI Snapshot"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "KPI query skipped." >> "$OUT"
select * from vw_day21_steady_state_score;
SQL

{
  echo
  echo "## 3. SLA Queue"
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
limit 30;
SQL

{
  echo
  echo "## 4. Governance Action Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Governance action query skipped." >> "$OUT"
select
  id,
  action_title,
  action_area,
  priority,
  owner_name,
  due_date,
  status,
  timeline_status
from vw_governance_action_queue
limit 30;
SQL

{
  echo
  echo "## 5. Exception Review Queue"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Exception query skipped." >> "$OUT"
select
  id,
  exception_area,
  exception_title,
  risk_level,
  owner_name,
  approval_status,
  expiry_date,
  exception_lifecycle
from vw_exception_review_queue
limit 30;
SQL

{
  echo
  echo "## 6. Management Signoffs"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Signoff query skipped." >> "$OUT"
select
  id,
  signoff_area,
  signoff_item,
  required_by_role,
  signoff_status,
  due_date,
  signoff_lifecycle
from vw_management_signoff_queue
limit 30;
SQL

{
  echo
  echo "## 7. Continuous Improvement"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "CI query skipped." >> "$OUT"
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
limit 30;
SQL

{
  echo
  echo "## 8. Standard Decisions Required"
  echo
  echo "- Confirm stale/critical log source action plan."
  echo "- Confirm incident and vulnerability SLA escalations."
  echo "- Confirm SOAR and suppression approvals remain governed."
  echo "- Confirm expiring exceptions have owner review."
  echo "- Confirm audit evidence gaps and next collection date."
} >> "$OUT"

MEETING_ID="GOV-MTG-$(date +%Y%m%d-%H%M%S)-$(echo "$CADENCE_ID" | tr -cd 'A-Za-z0-9')"
SAFE_MEETING_ID=$(sql_escape "$MEETING_ID")

run_psql <<SQL
insert into soc_governance_meetings (
  id,
  cadence_id,
  meeting_date,
  meeting_title,
  chair_name,
  attendees,
  summary,
  decisions,
  next_actions,
  evidence_file,
  status,
  created_at,
  updated_at
)
values (
  '$SAFE_MEETING_ID',
  '$SAFE_CADENCE_ID',
  current_date,
  'CyberSOC governance meeting - $SAFE_CADENCE_ID',
  '$SAFE_CHAIR_NAME',
  'SOC Manager, SOC Analyst, Platform Owner, Security Representatives',
  'Governance meeting report generated.',
  'Pending review during meeting.',
  'Review action queue and assign owners.',
  '$SAFE_OUT',
  'draft',
  now(),
  now()
)
on conflict (id) do nothing;

select id, cadence_id, meeting_date, meeting_title, chair_name, evidence_file, status
from soc_governance_meetings
order by created_at desc
limit 5;
SQL

echo
echo "Governance meeting report generated: $OUT"
ls -lh "$OUT"
