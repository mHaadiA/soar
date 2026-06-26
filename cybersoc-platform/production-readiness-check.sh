#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== Containers ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  ps

echo
echo "=== API Routes ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -s -o /tmp/cybersoc-health.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "http://127.0.0.1$ep"
done

echo
echo "=== Backend Health ==="
curl -s http://127.0.0.1:3001/health || true
echo

echo
echo "=== Port Listeners ==="
sudo ss -lntup | grep -E ':80|:443|:3002|:5514|:3001|:5432' || true

echo
echo "=== Database KPIs ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select 'threat_events' as metric, count(*) from threat_events
union all
select 'alerts', count(*) from alerts
union all
select 'incidents', count(*) from incidents
union all
select 'integrations', count(*) from integrations
union all
select 'log_sources', count(*) from log_source_register
union all
select 'analyst_tasks', count(*) from soc_analyst_tasks;

select state, count(*)
from pg_stat_activity
group by state
order by count(*) desc;
SQL

echo
echo "=== Recent Backend Errors ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  logs --since=10m backend | grep -E "Knex|Timeout|500|502|503|504|error" || echo "No recent critical backend errors found"

echo
echo "=== Cron Jobs ==="
crontab -l | grep -E "backup-production|retention-maintenance|promote-alerts|promote-incidents|daily-soc-management-report|create-analyst-tasks" || true
