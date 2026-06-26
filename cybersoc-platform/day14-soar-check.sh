#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day14-api.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep" || true
done

echo
echo "=== Run SOAR jobs ==="
./generate-soar-recommendations.sh
./create-soar-executions.sh
./generate-containment-exports.sh

echo
echo "=== SOAR KPIs ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select * from vw_soar_kpis;

select id, recommendation_type, target_control, indicator_type, indicator_value, severity, confidence, status
from vw_soar_recommendation_queue
limit 20;

select id, action_name, execution_mode, target_control, indicator_type, indicator_value, approval_status, execution_status, output_file
from vw_soar_execution_queue
limit 20;

select export_type, target_control, export_file, total_indicators, generated_at, status
from vw_containment_export_history
limit 20;
SQL

echo
echo "=== Export files ==="
find exports/containment -type f -maxdepth 3 2>/dev/null | sort | tail -20 || true

echo
echo "=== Scripts ==="
ls -lh \
  generate-soar-recommendations.sh \
  soar-action.sh \
  create-soar-executions.sh \
  generate-containment-exports.sh \
  soar-runner.sh \
  soar-runner-locked.sh

echo
echo "=== Cron ==="
crontab -l | grep soar-runner || true
