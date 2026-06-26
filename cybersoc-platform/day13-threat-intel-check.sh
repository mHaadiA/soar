#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day13-api.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep" || true
done

echo
echo "=== Run TI jobs ==="
./extract-iocs-from-events.sh
./match-iocs-against-events.sh
./promote-ioc-alerts.sh

echo
echo "=== Threat Intelligence KPIs ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select * from vw_ti_kpis;

select indicator_type, indicator_value, source_name, severity, confidence, total_matches, matches_24h, last_match
from vw_ioc_match_summary
order by matches_24h desc, total_matches desc
limit 20;

select indicator_type, indicator_value, target_control, approval_status, block_status, reason
from vw_blocklist_workflow
limit 20;

select source_name, source_type, integration_status, api_key_configured, health_status
from vw_ti_sources_health;
SQL

echo
echo "=== Scripts ==="
ls -lh \
  import-iocs-csv.sh \
  extract-iocs-from-events.sh \
  match-iocs-against-events.sh \
  promote-ioc-alerts.sh \
  request-block-ioc.sh \
  blocklist-action.sh \
  threat-intel-runner.sh \
  pull-misp-iocs.sh

echo
echo "=== Cron ==="
crontab -l | grep threat-intel-runner || true
