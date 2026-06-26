#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
DEST="backups/$TS"
mkdir -p "$DEST"

POSTGRES_USER_VALUE=$(docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml exec -T postgres sh -lc 'printf "%s" "$POSTGRES_USER"')
POSTGRES_DB_VALUE=$(docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml exec -T postgres sh -lc 'printf "%s" "$POSTGRES_DB"')

echo "Backing up database: $POSTGRES_DB_VALUE as user: $POSTGRES_USER_VALUE"

docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml exec -T postgres \
  pg_dump -U "$POSTGRES_USER_VALUE" "$POSTGRES_DB_VALUE" > "$DEST/postgres.sql"

cp .env "$DEST/env.backup" 2>/dev/null || true
cp docker-compose.production.yml "$DEST/" 2>/dev/null || true
cp docker-compose.fix.yml "$DEST/" 2>/dev/null || true
cp docker-compose.grafana.yml "$DEST/" 2>/dev/null || true
cp promote-alerts.sh "$DEST/" 2>/dev/null || true
cp soc-health-check.sh "$DEST/" 2>/dev/null || true
cp daily-soc-report.sh "$DEST/" 2>/dev/null || true
cp day3-onboarding-check.sh "$DEST/" 2>/dev/null || true

tar -czf "backups/cybersoc-backup-$TS.tar.gz" "$DEST"

echo "Backup created: backups/cybersoc-backup-$TS.tar.gz"
