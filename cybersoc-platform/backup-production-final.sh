#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
BACKUP_DIR="backups/final-production-$TS"
mkdir -p "$BACKUP_DIR"

echo "Creating final production backup in: $BACKUP_DIR"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom --verbose' \
  > "$BACKUP_DIR/cybersoc-db.dump"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --schema-only' \
  > "$BACKUP_DIR/cybersoc-schema.sql"

tar -czf "$BACKUP_DIR/cybersoc-configs-and-scripts.tar.gz" \
  docker-compose*.yml \
  nginx \
  grafana-dashboards \
  onboarding \
  imports \
  reports \
  exports \
  *.sh \
  *.md \
  .env 2>/dev/null || true

sha256sum "$BACKUP_DIR"/* > "$BACKUP_DIR/SHA256SUMS.txt"

cat > "$BACKUP_DIR/README.txt" <<README
CyberSOC Final Production Backup
Generated: $(date)
Directory: $BACKUP_DIR

Files:
- cybersoc-db.dump: PostgreSQL custom-format database dump
- cybersoc-schema.sql: PostgreSQL schema-only dump
- cybersoc-configs-and-scripts.tar.gz: compose files, scripts, dashboards, reports, onboarding docs
- SHA256SUMS.txt: backup integrity hashes

Restore note:
Use pg_restore into a clean PostgreSQL database with the same application version.
README

echo
echo "Backup completed:"
ls -lh "$BACKUP_DIR"
