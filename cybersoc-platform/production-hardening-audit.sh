#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Production Hardening Audit"
echo "============================================================"

echo
echo "=== 1. Container status ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -E 'frontend|api-shim|backend|postgres|redis|grafana|wazuh|elasticsearch' || true

echo
echo "=== 2. Exposed listening ports ==="
sudo ss -lntup | grep -E ':80|:443|:3000|:3001|:3002|:5432|:6379|:5514|:1514|:1515|:55000|:9200|:9201' || true

echo
echo "=== 3. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/hardening-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 4. HTTPS and headers ==="
curl -k -I https://127.0.0.1/ | head -30 || true

echo
echo "=== 5. NGINX config check ==="
docker exec cybersoc-platform-frontend-1 nginx -t

echo
echo "=== 6. Docker restart policies ==="
docker inspect \
  cybersoc-platform-frontend-1 \
  cybersoc-platform-backend-1 \
  cybersoc-platform-postgres-1 \
  cybersoc-platform-redis-1 \
  cybersoc-platform-api-shim-1 \
  --format '{{.Name}} restart={{.HostConfig.RestartPolicy.Name}}' 2>/dev/null || true

echo
echo "=== 7. Cron jobs ==="
crontab -l || true

echo
echo "=== 8. Disk usage ==="
df -h /
du -sh backups reports exports grafana-dashboards nginx 2>/dev/null || true

echo
echo "=== 9. Database counts ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select 'threat_events' as object, count(*) from threat_events
union all select 'alerts', count(*) from alerts
union all select 'incidents', count(*) from incidents
union all select 'integrations', count(*) from integrations
union all select 'detection_rules', count(*) from detection_rule_registry
union all select 'endpoint_inventory', count(*) from endpoint_inventory
union all select 'vulnerabilities', count(*) from soc_vulnerability_findings
union all select 'iocs', count(*) from soc_threat_iocs
union all select 'soar_recommendations', count(*) from soc_soar_recommendations
union all select 'maturity_domains', count(*) from soc_maturity_domains;
SQL

echo
echo "=== 10. Final hardening notes ==="
echo "Review externally exposed ports carefully."
echo "Recommended public/service ports:"
echo "- 80/tcp only for redirect"
echo "- 443/tcp for CyberSOC UI"
echo "- 5514/tcp+udp only for trusted syslog sources"
echo "- 1514/tcp and 1515/tcp only if onboarding Wazuh agents"
echo "- Keep PostgreSQL, Redis, backend, Wazuh API, Elasticsearch bound to localhost/private network."

echo
echo "PASS: Production hardening audit completed."
