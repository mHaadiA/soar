#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Latest Production Backup Discovery"
echo "============================================================"

echo
echo "=== Backup directories ==="
find backups -maxdepth 2 -type d 2>/dev/null | sort || true

echo
echo "=== Candidate DB backup files ==="
find backups -type f \( \
  -name "cybersoc-db.dump" -o \
  -name "*.dump" -o \
  -name "*db*.dump" -o \
  -name "*.sql" \
\) -printf "%T@ %s %p\n" 2>/dev/null | sort -nr | head -20 || true

LATEST_BACKUP_FILE="$(find backups -type f \( \
  -name "cybersoc-db.dump" -o \
  -name "*.dump" -o \
  -name "*db*.dump" \
\) -printf "%T@ %p\n" 2>/dev/null | sort -nr | awk 'NR==1 {print $2}')"

if [ -z "$LATEST_BACKUP_FILE" ]; then
  echo
  echo "ERROR: No database dump file found under backups/"
  echo "Run your backup script first, then retry."
  exit 1
fi

LATEST_BACKUP_DIR="$(dirname "$LATEST_BACKUP_FILE")"

echo
echo "=== Latest backup selected ==="
echo "BACKUP_DIR=$LATEST_BACKUP_DIR"
echo "BACKUP_FILE=$LATEST_BACKUP_FILE"
ls -lh "$LATEST_BACKUP_FILE"

echo
echo "=== Related files in backup directory ==="
ls -lh "$LATEST_BACKUP_DIR"

echo
echo "$LATEST_BACKUP_FILE" > /tmp/cybersoc-latest-backup-file.txt
echo "$LATEST_BACKUP_DIR" > /tmp/cybersoc-latest-backup-dir.txt

echo
echo "Latest backup discovery completed."
