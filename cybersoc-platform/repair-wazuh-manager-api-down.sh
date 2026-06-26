#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-manager-api-repair-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-manager-api-repair-$TS.log"
LATEST="$OUT_DIR/wazuh-manager-api-repair-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

echo "============================================================"
echo "Repair Wazuh Manager API Down / Container Unhealthy"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

if ! docker ps -a --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Manager container not found: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Docker inspect health and ports ==="
docker inspect "$MANAGER_CONTAINER" --format '
Name: {{.Name}}
Status: {{.State.Status}}
Health: {{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}
StartedAt: {{.State.StartedAt}}
RestartCount: {{.RestartCount}}
' || true

echo
echo "--- docker port ---"
docker port "$MANAGER_CONTAINER" || true

echo
echo "--- manager networks ---"
docker inspect "$MANAGER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' || true

echo
echo "--- manager IPs ---"
docker inspect "$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' || true

echo
echo "=== 3. Host API check before repair ==="
curl -k -s -o /tmp/wazuh-manager-api-before.out \
  -w "Host -> https://127.0.0.1:55000/ HTTP %{http_code}\n" \
  https://127.0.0.1:55000/ || true

cat /tmp/wazuh-manager-api-before.out 2>/dev/null || true
echo

echo
echo "=== 4. Manager logs before repair ==="
docker logs --tail 250 "$MANAGER_CONTAINER" 2>&1 | tee "$BACKUP_DIR/manager-logs-before.txt" || true

echo
echo "=== 5. Copy current ossec.conf backup ==="
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.current.bak" 2>/dev/null || true

echo
echo "=== 6. Check services and listening ports inside manager ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- processes ---"
ps -ef 2>/dev/null | grep -Ei "wazuh|ossec|api|python" | grep -v grep || true

echo
echo "--- recent ossec logs ---"
tail -n 120 /var/ossec/logs/ossec.log 2>/dev/null || true

echo
echo "--- api logs if present ---"
find /var/ossec/logs -maxdepth 2 -type f \( -iname "*api*" -o -iname "*wazuh*api*" \) -print 2>/dev/null | while read f; do
  echo "--- $f ---"
  tail -n 80 "$f" 2>/dev/null || true
done
' | tee "$BACKUP_DIR/inside-manager-before.txt" || true

echo
echo "=== 7. Try safe in-container Wazuh service restart ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
set +e
echo "Restarting Wazuh services inside container..."
/var/ossec/bin/wazuh-control restart
RC=$?
echo "wazuh-control restart exit code: $RC"
sleep 20
/var/ossec/bin/wazuh-control status 2>/dev/null || true
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true
exit 0
' || true

echo
echo "=== 8. Host API check after service restart ==="

sleep 10

API_CODE="$(curl -k -s -o /tmp/wazuh-manager-api-after-service-restart.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $API_CODE"
cat /tmp/wazuh-manager-api-after-service-restart.out 2>/dev/null || true
echo

if [ "$API_CODE" = "401" ] || [ "$API_CODE" = "200" ]; then
  echo "PASS: Wazuh Manager API is reachable after service restart."
  cp "$LOG" "$LATEST"
  exit 0
fi

echo
echo "=== 9. API still down. Check if recent syslog ossec.conf patch likely broke manager ==="

echo "--- current CyberSOC managed syslog block, if present ---"
grep -n -A40 -B5 "CyberSOC managed syslog source onboarding" "$BACKUP_DIR/ossec.conf.current.bak" || true

echo
echo "--- search for ossec/config errors in logs ---"
grep -Ei "error|invalid|ossec.conf|remote|syslog|configuration|fatal|critical" "$BACKUP_DIR/manager-logs-before.txt" "$BACKUP_DIR/inside-manager-before.txt" 2>/dev/null || true

echo
echo "=== 10. Locate latest pre-syslog ossec.conf backup ==="

LATEST_OSSEC_BACKUP="$(
  find backups -path '*wazuh-syslog-source-onboarding-*' -name 'ossec.conf.before-syslog.bak' -type f 2>/dev/null \
    | sort \
    | tail -n 1
)"

if [ -n "$LATEST_OSSEC_BACKUP" ] && [ -f "$LATEST_OSSEC_BACKUP" ]; then
  echo "Found backup: $LATEST_OSSEC_BACKUP"
  echo "Restoring this backup to manager to recover API/service health."

  cp "$LATEST_OSSEC_BACKUP" "$BACKUP_DIR/ossec.conf.restored-from.bak"

  docker cp "$LATEST_OSSEC_BACKUP" "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf"

  echo
  echo "=== 11. Restart manager container after restoring ossec.conf ==="
  docker restart "$MANAGER_CONTAINER"

  echo "Waiting for manager startup..."
  sleep 60

  echo
  echo "=== 12. Check API after ossec.conf restore ==="
  API_CODE2="$(curl -k -s -o /tmp/wazuh-manager-api-after-restore.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
  echo "Host -> Manager API HTTP $API_CODE2"
  cat /tmp/wazuh-manager-api-after-restore.out 2>/dev/null || true
  echo

  echo
  echo "--- manager health after restore ---"
  docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager' || true

  echo
  echo "--- manager logs after restore ---"
  docker logs --tail 160 "$MANAGER_CONTAINER" 2>&1 | tee "$BACKUP_DIR/manager-logs-after-restore.txt" || true

  if [ "$API_CODE2" = "401" ] || [ "$API_CODE2" = "200" ]; then
    echo
    echo "PASS: Wazuh Manager API recovered after restoring ossec.conf."
    echo
    echo "Important: syslog onboarding was likely misconfigured or manager did not accept the patch."
    echo "We will re-add syslog later using a safer method after manager is stable."
    cp "$LOG" "$LATEST"
    exit 0
  fi
else
  echo "No pre-syslog ossec.conf backup found."
fi

echo
echo "=== 13. API still down. Restart manager container without config restore ==="

docker restart "$MANAGER_CONTAINER"

echo "Waiting for manager container restart..."
sleep 75

API_CODE3="$(curl -k -s -o /tmp/wazuh-manager-api-after-container-restart.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $API_CODE3"
cat /tmp/wazuh-manager-api-after-container-restart.out 2>/dev/null || true
echo

echo
echo "=== 14. Final logs ==="
docker logs --tail 300 "$MANAGER_CONTAINER" 2>&1 | tee "$BACKUP_DIR/manager-logs-final.txt" || true

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- final wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- final ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- final ossec log errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|api|55000|remote|syslog" /var/ossec/logs/ossec.log 2>/dev/null | tail -120 || true
' | tee "$BACKUP_DIR/inside-manager-final.txt" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$API_CODE3" = "401" ] || [ "$API_CODE3" = "200" ]; then
  echo "PASS: Wazuh Manager API recovered."
else
  echo "FAIL: Wazuh Manager API is still down."
  echo
  echo "Please paste these focused outputs:"
  echo "1) reports/wazuh-console/wazuh-manager-api-repair-latest.log section 14"
  echo "2) docker logs --tail 200 $MANAGER_CONTAINER"
fi
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"

if [ "$API_CODE3" != "401" ] && [ "$API_CODE3" != "200" ]; then
  exit 1
fi
