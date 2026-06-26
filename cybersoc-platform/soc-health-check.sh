#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== Container Status ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml ps

echo
echo "=== Backend Health ==="
curl -s http://127.0.0.1:3001/health || true

echo
echo "=== Elasticsearch Health ==="
curl -s http://127.0.0.1:9201/_cluster/health?pretty || true

echo
echo "=== Event Counts ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
select count(*) as integrations from integrations;
select count(*) as threat_events from threat_events;
select count(*) as alerts from alerts;
select count(*) as incidents from incidents;
SQL
