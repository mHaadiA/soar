#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== Container status ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -E 'wazuh|frontend|backend|postgres|api-shim' || true

echo
echo "=== Wazuh ports ==="
sudo ss -lntup | grep -E ':1514|:1515|:55000|:5601|:9200' || true

echo
echo "=== CyberSOC API routes ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day10-api.out -w "$ep HTTPS %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep" || true
done

echo
echo "=== Endpoint inventory ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select hostname, ip_address, os_type, endpoint_role, criticality, agent_status, onboarding_status, last_seen
from endpoint_inventory
order by hostname;

select hostname, ip_address, os_type, task_name, task_status, assigned_team, due_date, due_status
from vw_endpoint_task_queue
order by due_date, hostname;
SQL

echo
echo "=== Onboarding guides ==="
ls -lh onboarding/linux-wazuh-agent-onboarding.md onboarding/windows-ad-wazuh-agent-onboarding.md
