#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day11-api.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep" || true
done

echo
echo "=== Run enrichment and alert promotion ==="
./enrich-windows-ad-events.sh
./promote-identity-alerts.sh

echo
echo "=== Identity enrichment status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select
  case
    when count(*) = 0 then 'NO WINDOWS/AD EVENTS IN LAST 24H'
    when count(*) filter (where windows_event_id is not null) > 0
     and count(*) filter (where parser_name = 'windows_ad_parser') > 0
    then 'PASS: Windows/AD enrichment working'
    else 'PARTIAL: Windows/AD events exist but enrichment incomplete'
  end as status,
  count(*) as windows_ad_events_24h,
  count(*) filter (where windows_event_id is not null) as with_event_id,
  count(*) filter (where account_name is not null) as with_account,
  count(*) filter (where computer_name is not null) as with_computer,
  count(*) filter (where parser_name = 'windows_ad_parser') as parsed
from threat_events
where timestamp > now() - interval '24 hours'
  and normalized_source_type in ('windows','active_directory');

select * from vw_identity_event_summary limit 20;
select * from vw_identity_alert_summary limit 20;
SQL

echo
echo "=== Cron jobs ==="
crontab -l | grep -E "enrich-windows-ad-events|promote-identity-alerts" || true
