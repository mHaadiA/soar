#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT="reports/executive/cybersoc-executive-report-$TS.md"

mkdir -p reports/executive

{
echo "# CyberSOC Executive Management Report"
echo
echo "**Generated:** $(date)"
echo "**Reporting period:** Last 7 days / current operational snapshot"
echo
echo "## 1. Executive Summary"
echo
echo "CyberSOC platform capabilities now include event ingestion, alerting, incident management, threat intelligence, vulnerability risk management, SOAR export-only containment, reporting, and governance dashboards."
echo
echo "## 2. Executive KPIs"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_executive_soc_kpis;"'

echo
echo "## 3. SOC Maturity Scorecard"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select domain_name, current_score, target_score, achievement_percent, maturity_level, owner_name from vw_soc_maturity_scorecard;"'

echo
echo "## 4. Top Executive Risks"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select risk_title, risk_category, severity, likelihood, risk_score, owner_name, due_date, risk_status from vw_executive_top_risks limit 10;"'

echo
echo "## 5. Compliance Status"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_compliance_status_summary;"'

echo
echo "## 6. Management Action Tracker"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_management_action_tracker;"'

echo
echo "## 7. Recommended Management Decisions"
echo
echo "- Approve completion of endpoint and AD telemetry onboarding."
echo "- Approve integration of real vulnerability scanner feeds."
echo "- Approve MISP API key configuration and trusted threat-feed process."
echo "- Review whether SOAR containment should remain export-only or move to controlled API execution."
echo "- Approve SOC operating model: shift handover, daily reporting, weekly executive reporting, and monthly maturity review."
echo
echo "## 8. Current Open Gaps"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select framework_name, control_id, control_title, implementation_status, gap_summary, remediation_plan from vw_compliance_control_detail where implementation_status <> '\''implemented'\'' limit 20;"'

} > "$OUT"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into soc_management_reports (
  id,
  report_type,
  report_period_start,
  report_period_end,
  report_file,
  generated_by,
  status
)
values (
  'MGMT-REPORT-' || md5('$OUT'),
  'weekly_executive',
  current_date - 7,
  current_date,
  '$OUT',
  'soc-reporting-engine',
  'generated'
)
on conflict (id) do nothing;

select id, report_type, report_file, created_at
from soc_management_reports
order by created_at desc
limit 5;
SQL

echo "Executive report generated: $OUT"
