#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
DEST="backups/production-$TS"
mkdir -p "$DEST"

POSTGRES_USER_VALUE=$(docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml exec -T postgres sh -lc 'printf "%s" "$POSTGRES_USER"')
POSTGRES_DB_VALUE=$(docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml exec -T postgres sh -lc 'printf "%s" "$POSTGRES_DB"')

echo "Backing up database $POSTGRES_DB_VALUE as $POSTGRES_USER_VALUE"

docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml exec -T postgres \
  pg_dump -U "$POSTGRES_USER_VALUE" "$POSTGRES_DB_VALUE" > "$DEST/postgres.sql"

cp .env "$DEST/env.backup" 2>/dev/null || true
cp docker-compose*.yml "$DEST/" 2>/dev/null || true
cp -r nginx "$DEST/nginx" 2>/dev/null || true
cp -r api-shim "$DEST/api-shim" 2>/dev/null || true
cp -r grafana-provisioning "$DEST/grafana-provisioning" 2>/dev/null || true
cp -r grafana-dashboards "$DEST/grafana-dashboards" 2>/dev/null || true
cp *.sh "$DEST/" 2>/dev/null || true

tar -czf "backups/cybersoc-production-backup-$TS.tar.gz" "$DEST"

echo "Backup created: backups/cybersoc-production-backup-$TS.tar.gz"
ls -lh "backups/cybersoc-production-backup-$TS.tar.gz"
