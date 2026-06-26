#!/bin/bash
BACKUP_DIR="/opt/soc-backups"
TIMESTAMP=$(date +%F_%H%M%S)
mkdir -p $BACKUP_DIR

echo "📦 Backing up SOC volumes..."
docker compose down
tar czf $BACKUP_DIR/soc-platform_$TIMESTAMP.tar.gz \
  /var/lib/docker/volumes/soc-platform_*/_data \
  ./config ./docker-compose.yml ./.env

docker compose up -d
echo "✅ Backup complete: $BACKUP_DIR/soc-platform_$TIMESTAMP.tar.gz"
