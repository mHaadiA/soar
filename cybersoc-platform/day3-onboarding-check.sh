#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "=== CyberSOC Ingestion Ports ==="
sudo ss -lntup | grep 5514 || true
sudo ss -lnuap | grep 5514 || true

echo
echo "=== Recent Backend Ingestion Logs ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml logs --tail=50 backend | grep -i "Ingested syslog" || true

echo
echo "=== Log Source Register ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "select * from vw_log_source_dashboard;"'

echo
echo "=== Recent Events ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "select timestamp, source, type, severity, description from threat_events order by timestamp desc limit 10;"'

echo
echo "=== Onboarding Tasks ==="
docker compose -f docker-compose.production.yml -f docker-compose.fix.yml exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "select id, source_id, task, status, owner, due_date from onboarding_tasks order by due_date, id;"'
