#!/usr/bin/env bash
set -euo pipefail
cd /home/sajjad/cybersoc-platform
REPORT_DIR="reports/cybersoc-command-center"
TS="$(date -u +%Y%m%dT%H%M%SZ)"
LOG="$REPORT_DIR/rollback-cybersoc-command-center-wazuh-architecture-$TS.log"
mkdir -p "$REPORT_DIR"
exec > >(tee -a "$LOG") 2>&1
if [ $# -gt 0 ]; then BACKUP_DIR="$1"; elif [ -f "$REPORT_DIR/latest-backup-dir.txt" ]; then BACKUP_DIR="$(cat "$REPORT_DIR/latest-backup-dir.txt")"; else echo "ERROR: backup directory required"; exit 1; fi
if [ ! -d "$BACKUP_DIR" ]; then echo "ERROR: Backup directory not found: $BACKUP_DIR"; exit 1; fi
SAFETY_BACKUP="backups/cybersoc-command-center-pre-rollback-$TS"
mkdir -p "$SAFETY_BACKUP"
cp -a cybersoc-command-center-api "$SAFETY_BACKUP/" || true
cp -a cybersoc-command-center-data "$SAFETY_BACKUP/" || true
cp -a siem-soar-wazuh-ui "$SAFETY_BACKUP/" || true
cp -a docker-compose.cybersoc-command-center.yml "$SAFETY_BACKUP/" || true
echo "Rollback source: $BACKUP_DIR"
echo "Pre-rollback safety backup: $SAFETY_BACKUP"
rm -rf cybersoc-command-center-api siem-soar-wazuh-ui
cp -a "$BACKUP_DIR/cybersoc-command-center-api" ./
cp -a "$BACKUP_DIR/siem-soar-wazuh-ui" ./
if [ -d "$BACKUP_DIR/cybersoc-command-center-data" ]; then rm -rf cybersoc-command-center-data; cp -a "$BACKUP_DIR/cybersoc-command-center-data" ./; fi
cp -a "$BACKUP_DIR/docker-compose.cybersoc-command-center.yml" ./docker-compose.cybersoc-command-center.yml
node --check cybersoc-command-center-api/server.js
node --check siem-soar-wazuh-ui/app.js
docker compose -f docker-compose.cybersoc-command-center.yml up -d --no-build
sleep 8
curl -fsS http://127.0.0.1:8088/cybersoc-api/health >/dev/null
echo "Rollback complete. CyberSOC 8088 health endpoint is reachable."
