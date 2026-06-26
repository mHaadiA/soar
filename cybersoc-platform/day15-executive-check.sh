#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day15-api.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep" || true
done

echo
echo "=== Executive KPI and scorecard ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select * from vw_executive_soc_kpis;

select
  domain_name,
  current_score,
  target_score,
  achievement_percent,
  maturity_level,
  owner_name
from vw_soc_maturity_scorecard;

select * from vw_compliance_status_summary;

select
  risk_title,
  risk_category,
  severity,
  likelihood,
  risk_score,
  owner_name,
  due_date,
  risk_status
from vw_executive_top_risks
limit 20;

select * from vw_management_action_tracker;
SQL

echo
echo "=== Generate executive report ==="
./weekly-executive-report.sh

echo
echo "=== Latest executive reports ==="
ls -lh reports/executive | tail -10

echo
echo "=== Management pack files ==="
ls -lh MANAGEMENT-REPORTING-PACK.md
ls -lh grafana-dashboards/executive-soc-scorecard.json

echo
echo "=== Cron ==="
crontab -l | grep weekly-executive-report || true
