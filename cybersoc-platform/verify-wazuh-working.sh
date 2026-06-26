#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/wazuh-working-verification-latest.log"
exec > >(tee -a "$LOG") 2>&1

echo "=== Wazuh containers ==="
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== Indexer health ==="
curl -k -s -o /tmp/wazuh-indexer.out -w "Indexer HTTP %{http_code}\n" https://127.0.0.1:9200/ || true
cat /tmp/wazuh-indexer.out
echo

echo
echo "=== Manager API ==="
curl -k -s -o /tmp/wazuh-manager.out -w "Manager API HTTP %{http_code}\n" https://127.0.0.1:55000/ || true
cat /tmp/wazuh-manager.out
echo

echo
echo "=== Dashboard ==="
curl -s -o /tmp/wazuh-dashboard.out -w "Dashboard HTTP %{http_code}\n" http://127.0.0.1:5601/ || true
head -c 1000 /tmp/wazuh-dashboard.out
echo

echo
echo "=== Dashboard important logs ==="
docker logs --tail 200 cybersoc-wazuh-dashboard-1 2>&1 | \
  grep -Ei "fatal|security_exception|authentication failed|No living|ECONNREFUSED|not ready" || true

echo
echo "Verification saved to: $LOG"
