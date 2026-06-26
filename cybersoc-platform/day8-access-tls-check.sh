#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== HTTPS / NGINX ==="
docker exec cybersoc-platform-frontend-1 nginx -t
curl -k -I https://127.0.0.1/ | head -5

echo
echo "=== API Shim Routes ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day8-api.out -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" "https://127.0.0.1$ep"
done

echo
echo "=== Users and Roles ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select role_id, role_name, permission_count from vw_role_permission_summary;
select email, name, role_name, is_active from vw_user_access_review order by role_name, email;
SQL

echo
echo "=== Exposed Ports ==="
sudo ss -lntup | grep -E ':80|:443|:3002|:5514|:3001|:5432' || true

echo
echo "=== Frontend Logs ==="
docker logs --tail=40 cybersoc-platform-frontend-1
