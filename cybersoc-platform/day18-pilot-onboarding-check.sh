#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 18 Pilot Onboarding Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day18-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Syslog and Wazuh listeners ==="
sudo ss -lntup | grep -E ':5514|:1514|:1515|:55000' || true

echo
echo "=== 3. Run production ingestion validation ==="
./validate-production-ingestion.sh

echo
echo "=== 4. Wazuh pilot status ==="
./check-wazuh-pilot.sh || true

echo
echo "=== 5. Pilot database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_pilot_onboarding_summary;

select
  id,
  pilot_area,
  pilot_name,
  source_ip,
  hostname,
  owner_team,
  priority,
  pilot_status,
  target_date,
  timeline_status
from vw_pilot_onboarding_detail;

select
  source_name,
  source_ip,
  source_type,
  events_24h,
  parsed_events_24h,
  latest_event_seen,
  ingestion_status
from vw_log_source_ingestion_health;

select
  vendor,
  product,
  source_type,
  parser_name,
  events_24h,
  avg_parser_quality,
  last_seen
from vw_parser_quality_summary
order by events_24h desc;
SQL

echo
echo "=== 6. Required files ==="
ls -lh \
  check-syslog-pilot.sh \
  validate-production-ingestion.sh \
  collect-pilot-evidence.sh \
  pilot-action.sh \
  check-wazuh-pilot.sh \
  grafana-dashboards/pilot-onboarding-dashboard.json

echo
echo "============================================================"
echo "DAY 18 RESULT"
echo "============================================================"
echo "PASS: Day 18 pilot onboarding framework created."
echo "Next: confirm real packet/event flow from FortiAnalyzer/WAF, then onboard one Wazuh agent pilot."
echo "============================================================"
