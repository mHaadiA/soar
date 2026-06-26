#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-manager-recreate-network-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-manager-recreate-network-$TS.log"
LATEST="$OUT_DIR/wazuh-manager-recreate-network-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
MANAGER_IMAGE="wazuh/wazuh-manager:4.7.0"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

TARGET_NETWORK="cybersoc-platform_cybersoc-network"

echo "============================================================"
echo "Recreate Wazuh Manager with correct Docker network"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

echo
echo "=== 2. Verify target network exists ==="

if ! docker network inspect "$TARGET_NETWORK" >/dev/null 2>&1; then
  echo "ERROR: target network does not exist: $TARGET_NETWORK"
  echo
  echo "Available networks:"
  docker network ls
  exit 1
fi

echo "Target network exists: $TARGET_NETWORK"

echo
echo "=== 3. Backup current manager inspect/config/logs ==="

docker inspect "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.inspect.before.json" 2>/dev/null || true
docker logs --tail 300 "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.logs.before.txt" 2>&1 || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.current.working" 2>/dev/null || true

echo
echo "=== 4. Export current manager config/data needed for recreate ==="

HOST_MANAGER_DIR="wazuh-manager-recovered"
mkdir -p "$HOST_MANAGER_DIR/etc"

# Preserve the repaired ossec.conf from the running container.
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$HOST_MANAGER_DIR/etc/ossec.conf"

# Preserve API/security files if present.
docker cp "$MANAGER_CONTAINER:/var/ossec/api/configuration" "$HOST_MANAGER_DIR/api-configuration" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/client.keys" "$HOST_MANAGER_DIR/etc/client.keys" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/local_internal_options.conf" "$HOST_MANAGER_DIR/etc/local_internal_options.conf" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/internal_options.conf" "$HOST_MANAGER_DIR/etc/internal_options.conf" 2>/dev/null || true

cp -a "$HOST_MANAGER_DIR" "$BACKUP_DIR/wazuh-manager-recovered.snapshot"

echo "Recovered manager config exported to: $HOST_MANAGER_DIR"

echo
echo "=== 5. Stop/remove broken-network manager container ==="

docker rm -f "$MANAGER_CONTAINER" 2>/dev/null || true

echo
echo "=== 6. Recreate Wazuh Manager on correct network ==="

# Bind host ports again. Port 55000 is exposed on localhost for host checks.
# Syslog UDP 514 and agent ports 1514/1515 are also restored.
docker run -d \
  --name "$MANAGER_CONTAINER" \
  --network "$TARGET_NETWORK" \
  --restart unless-stopped \
  -p 127.0.0.1:55000:55000 \
  -p 127.0.0.1:1514:1514/tcp \
  -p 127.0.0.1:1515:1515/tcp \
  -p 127.0.0.1:514:514/udp \
  -v "$PWD/$HOST_MANAGER_DIR/etc/ossec.conf:/var/ossec/etc/ossec.conf:rw" \
  "$MANAGER_IMAGE"

echo "Waiting for manager startup..."
sleep 90

echo
echo "=== 7. Check recreated manager network/IP ==="

MANAGER_NETWORKS="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null || true
)"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

echo "Manager networks:"
echo "$MANAGER_NETWORKS"
echo "Manager IP: $MANAGER_IP"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: recreated manager still has no Docker IP."
  docker inspect "$MANAGER_CONTAINER" --format 'NetworkMode={{.HostConfig.NetworkMode}}'
  exit 1
fi

echo
echo "=== 8. Check Wazuh services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control status 2>/dev/null || true
echo
echo "--- ports inside manager ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true
echo
echo "--- recent ossec errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|wazuh-db|wazuh-apid" /var/ossec/logs/ossec.log 2>/dev/null | tail -80 || true
' | tee "$BACKUP_DIR/manager-status-after-recreate.txt" || true

echo
echo "=== 9. Verify Manager API from host ==="

HOST_CODE="$(curl -k -s -o /tmp/wazuh-manager-api-recreate-host.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $HOST_CODE"
cat /tmp/wazuh-manager-api-recreate-host.out 2>/dev/null || true
echo

echo
echo "=== 10. Verify Manager API from inside Docker network ==="

NET_TEST="$(
docker run --rm --network "$TARGET_NETWORK" "$MANAGER_IMAGE" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

if [ -z "$PY" ]; then
  echo "PYTHON_MISSING"
  exit 0
fi

"$PY" - <<PYCODE
import ssl, urllib.request
ctx = ssl._create_unverified_context()
for host in ["cybersoc-wazuh-manager-1", "'''$MANAGER_IP'''"]:
    try:
        r = urllib.request.urlopen("https://%s:55000/" % host, context=ctx, timeout=8)
        print("%s HTTP %s" % (host, r.status))
    except Exception as e:
        msg = str(e)
        if "HTTP Error 401" in msg:
            print("%s HTTP 401" % host)
        else:
            print("%s ERROR %s" % (host, msg))
PYCODE
' 2>/dev/null || true
)"

echo "$NET_TEST"

if ! echo "$NET_TEST" | grep -Eq 'HTTP (200|401)'; then
  echo "WARNING: network API test did not confirm reachability. Continuing to dashboard rewrite may still fail."
fi

echo
echo "=== 11. Restart Wazuh Dashboard after manager recreate ==="

if docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  docker restart "$DASHBOARD_CONTAINER" || true
fi

echo
echo "=== 12. Final container status ==="

docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$HOST_CODE" = "401" ] || [ "$HOST_CODE" = "200" ]; then
  echo "SUCCESS: Wazuh Manager recreated with correct network and API reachable."
  echo
  echo "Next run:"
  echo "  ./fix-wazuh-api-offline-final.sh"
else
  echo "PARTIAL: Manager recreated, but host API check is not yet reachable."
  echo "Still try the dashboard network fix next because Docker network may be working:"
  echo "  ./fix-wazuh-api-offline-final.sh"
fi
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
