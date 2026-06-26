#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

LATEST_BACKUP=$(ls -td backups/final-production-* 2>/dev/null | head -1)

if [ -z "$LATEST_BACKUP" ]; then
  echo "ERROR: No final production backup found."
  exit 1
fi

echo "Verifying backup: $LATEST_BACKUP"

echo
echo "=== Files ==="
ls -lh "$LATEST_BACKUP"

echo
echo "=== Required backup files ==="

for f in \
  "$LATEST_BACKUP/cybersoc-db.dump" \
  "$LATEST_BACKUP/cybersoc-schema.sql" \
  "$LATEST_BACKUP/cybersoc-configs-and-scripts.tar.gz" \
  "$LATEST_BACKUP/SHA256SUMS.txt"
do
  if [ ! -f "$f" ]; then
    echo "ERROR: Missing backup file: $f"
    exit 1
  fi
done

echo "All required backup files exist."

echo
echo "=== SHA256 verification ==="
sha256sum -c "$LATEST_BACKUP/SHA256SUMS.txt"

echo
echo "=== PostgreSQL dump metadata ==="
docker cp "$LATEST_BACKUP/cybersoc-db.dump" cybersoc-platform-postgres-1:/tmp/cybersoc-db.dump

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'pg_restore -l /tmp/cybersoc-db.dump | head -40'

echo
echo "PASS: Backup is present, checksums are valid, and PostgreSQL dump is readable."
