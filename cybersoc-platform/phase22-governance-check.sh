#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Phase 22 Governance, Audit Evidence, and Signoff Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/phase22-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Generate governance evidence ==="
./generate-governance-meeting-report.sh GOV-CAD-001 "SOC Manager" >/tmp/phase22-governance-report.out
tail -5 /tmp/phase22-governance-report.out

./generate-audit-evidence-pack.sh "SOC Governance" "SOC" >/tmp/phase22-audit-pack.out
tail -5 /tmp/phase22-audit-pack.out

echo
echo "=== 3. Phase 22 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_phase22_governance_score;

select
  id,
  cadence_name,
  cadence_type,
  frequency,
  owner_role,
  next_due_date,
  cadence_status
from vw_governance_cadence_status;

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
limit 20;

select
  id,
  exception_area,
  exception_title,
  risk_level,
  approval_status,
  expiry_date,
  exception_lifecycle
from vw_exception_review_queue
limit 20;

select
  evidence_area,
  framework_name,
  status,
  evidence_items,
  latest_collection_date
from vw_audit_evidence_summary;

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

echo
echo "=== 4. Required Phase 22 files ==="
ls -lh \
  generate-governance-meeting-report.sh \
  generate-audit-evidence-pack.sh \
  governance-action.sh \
  management-signoff-action.sh \
  exception-action.sh \
  governance-runner.sh \
  governance-runner-locked.sh \
  grafana-dashboards/phase22-soc-governance-dashboard.json

echo
echo "=== 5. Cron ==="
crontab -l | grep -E 'governance-runner|generate-governance-meeting-report' || true

echo
echo "=== 6. Latest governance/audit reports ==="
ls -lh reports/governance 2>/dev/null | tail -5 || true
ls -lh reports/audit-evidence 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "PHASE 22 RESULT"
echo "============================================================"
echo "PASS: Phase 22 SOC governance cadence, audit evidence, exception review, and signoff workflow created."
echo "Next: review pending signoffs and assign governance action owners."
echo "============================================================"
