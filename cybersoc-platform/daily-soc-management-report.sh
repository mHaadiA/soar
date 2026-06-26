#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT="reports/daily/soc-management-report-$TS.md"

mkdir -p reports/daily

{
echo "# CyberSOC Daily Management Report"
echo
echo "**Generated:** $(date)"
echo
echo "## 1. Executive KPIs"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_soc_daily_kpis;"'

echo
echo "## 2. Top Alert Types - Last 24 Hours"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select rule_id, title, severity, mitre_tactic, mitre_technique, alerts, last_seen from vw_soc_daily_alert_summary limit 15;"'

echo
echo "## 3. Top Event Sources - Last 24 Hours"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select source, events, last_seen from vw_soc_daily_source_summary limit 15;"'

echo
echo "## 4. Open / Recent Incidents"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select incident_number, title, priority, severity, status, assigned_to, sla_status from vw_soc_daily_incident_summary limit 20;"'

echo
echo "## 5. Analyst Queue"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select task_type, title, priority, assigned_to, status, due_at from vw_soc_analyst_open_queue limit 20;"'

echo
echo "## 6. Management Notes"
echo
echo "- Review P1/P2 incidents and breached SLA items."
echo "- Confirm firewall, WAF, EDR, and other log sources remain active."
echo "- Confirm analyst handover is completed at shift change."
echo "- Escalate unresolved critical incidents to SOC Manager / CIO as per escalation matrix."

} > "$OUT"

echo "Report generated: $OUT"
