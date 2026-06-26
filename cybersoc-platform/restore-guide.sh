#!/usr/bin/env bash
set -e

BACKUP_TAR="$1"

if [ -z "$BACKUP_TAR" ]; then
  echo "Usage: ./restore-guide.sh backups/cybersoc-production-backup-YYYY-MM-DD-HHMMSS.tar.gz"
  exit 1
fi

cat <<GUIDE
CyberSOC Restore Guide
======================

Backup file:
$BACKUP_TAR

Recommended restore procedure:

1. Stop application services except Postgres:
   docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml stop backend frontend grafana api-shim

2. Extract backup:
   mkdir -p /tmp/cybersoc-restore
   tar -xzf "$BACKUP_TAR" -C /tmp/cybersoc-restore

3. Locate postgres.sql:
   find /tmp/cybersoc-restore -name postgres.sql

4. Restore database only after confirming target DB:
   docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml exec -T postgres sh -c 'psql -U "\$POSTGRES_USER" -d "\$POSTGRES_DB"' < /tmp/cybersoc-restore/<folder>/postgres.sql

5. Restart stack:
   docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml up -d

6. Validate:
   curl http://127.0.0.1/api/health
   curl http://127.0.0.1/api/threats
   docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml ps

GUIDE
