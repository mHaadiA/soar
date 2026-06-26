#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/tuning"
OUT="$OUT_DIR/day19-alert-tuning-operational-acceptance-$TS.md"

mkdir -p "$OUT_DIR"

{
echo "# CyberSOC Day 19 Alert Tuning and Operational Acceptance Report"
echo
echo "**Generated:** $(date)"
echo
echo "## 1. Tuning KPIs"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select * from vw_day19_tuning_kpis;"'

echo
echo "## 2. Top Alert Noise"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select rule_id, title, severity, source, alerts_24h, alerts_7d, last_seen from vw_alert_noise_summary limit 20;"'

echo
echo "## 3. Tuning Candidates"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, rule_id, alert_title, severity, candidate_type, alert_count_24h, status, recommendation from vw_tuning_candidate_queue limit 30;"'

echo
echo "## 4. Detection Rule Performance"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select rule_id, rule_name, severity, alerts_24h, alerts_7d, noise_score, noise_band, tuning_status from vw_detection_rule_performance limit 30;"'

echo
echo "## 5. Operational Acceptance"
echo
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -c "select id, acceptance_area, acceptance_item, current_state, acceptance_status, owner_team, signed_off_by from vw_operational_acceptance_detail;"'

echo
echo "## 6. Recommended SOC Manager Actions"
echo
echo "- Review pending tuning candidates."
echo "- Do not enable suppressions until a human confirms they are safe."
echo "- Confirm one real production source has continuous events."
echo "- Sign off operational acceptance items after evidence review."
echo "- Repeat this report daily during pilot operations."
} > "$OUT"

echo "Day 19 tuning report generated: $OUT"
cat "$OUT"
