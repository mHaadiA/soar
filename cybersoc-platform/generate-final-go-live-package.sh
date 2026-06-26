#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/go-live"
OUT="$OUT_DIR/day20-final-go-live-package-$TS.md"

mkdir -p "$OUT_DIR"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

{
echo "# CyberSOC Final Go-Live Package"
echo
echo "**Generated:** $(date)"
echo "**Purpose:** Formal production pilot handover and go-live readiness package"
echo

echo "## 1. Executive Summary"
echo
echo "CyberSOC is configured with production-ready monitoring, enrichment, detection, incident workflow, dashboards, threat intelligence, SOAR export-only containment, vulnerability risk management, and executive reporting."
echo
echo "The remaining production activities are real source onboarding, endpoint agent rollout, scanner feed integration, MISP API configuration, and formal signoff."

echo
echo "## 2. API and Platform Health"
echo
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/glp-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "## 3. Go-Live Package Checklist"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, package_area, package_item, status, owner_name, signoff_required, signed_off_by, signed_off_at from soc_go_live_package order by id;"'

echo
echo "## 4. Production Onboarding Status"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, onboarding_area, item_name, priority, status, target_date, timeline_status from vw_production_onboarding_queue order by priority, target_date;"'

echo
echo "## 5. Pilot Onboarding Status"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, pilot_area, pilot_name, source_ip, hostname, pilot_status, target_date, timeline_status from vw_pilot_onboarding_detail order by priority, target_date;"'

echo
echo "## 6. Operational Acceptance"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, acceptance_area, acceptance_item, current_state, acceptance_status, owner_team, signed_off_by from vw_operational_acceptance_detail order by id;"'

echo
echo "## 7. Executive KPIs"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_executive_soc_kpis;"'

echo
echo "## 8. SOC Maturity Scorecard"
echo
$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select domain_name, current_score, target_score, achievement_percent, maturity_level, owner_name from vw_soc_maturity_scorecard;"'

echo
echo "## 9. Required Documents"
echo
echo "- SOC-ANALYST-OPERATING-PROCEDURE.md"
echo "- CYBERSOC-OPERATIONS-RUNBOOK.md"
echo "- CYBERSOC-HANDOVER-PACK.md"
echo "- MANAGEMENT-REPORTING-PACK.md"
echo "- PRODUCTION-READINESS-CHECKLIST.md"
echo "- reports/executive/"
echo "- reports/handover/"
echo "- reports/go-live/"

echo
echo "## 10. Formal Go-Live Decision Points"
echo
echo "1. Confirm final backup verification is accepted."
echo "2. Confirm at least one real production source is validated."
echo "3. Confirm SOC Manager accepts alert tuning workflow."
echo "4. Confirm SOAR remains export-only unless enforcement is separately approved."
echo "5. Confirm endpoint/Wazuh pilot rollout plan."
echo "6. Confirm scanner and MISP integration schedule."
echo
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
update soc_go_live_package
set
  evidence_file = '$OUT',
  evidence_summary = 'Final go-live package generated.',
  updated_at = now()
where id = 'GLP-009';

select id, package_area, package_item, status, evidence_file
from soc_go_live_package
order by id;
SQL

echo "Final go-live package generated: $OUT"
cat "$OUT"
