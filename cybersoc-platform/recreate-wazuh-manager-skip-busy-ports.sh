#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-manager-recreate-skip-busy-ports-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-manager-recreate-skip-busy-ports-$TS.log"
LATEST="$OUT_DIR/wazuh-manager-recreate-skip-busy-ports-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
MANAGER_IMAGE="wazuh/wazuh-manager:4.7.0"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
TARGET_NETWORK="cybersoc-platform_cybersoc-network"
HOST_MANAGER_DIR="wazuh-manager-recovered"

echo "============================================================"
echo "Recreate Wazuh Manager, skipping busy host ports"
echo "============================================================"

echo
echo "=== 1. Show current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

echo
echo "=== 2. Show processes/containers using Wazuh ports ==="
echo "--- TCP 1514/1515/55000 ---"
sudo ss -lntup 2>/dev/null | grep -E ':1514|:1515|:55000' || true

echo
echo "--- UDP 514 ---"
sudo ss -lnup 2>/dev/null | grep -E ':514' || true

echo
echo "=== 3. Ensure target Docker network exists ==="
if ! docker network inspect "$TARGET_NETWORK" >/dev/null 2>&1; then
  echo "ERROR: target network missing: $TARGET_NETWORK"
  docker network ls
  exit 1
fi

echo "Target network OK: $TARGET_NETWORK"

echo
echo "=== 4. Ensure recovered ossec.conf exists ==="

if [ ! -f "$HOST_MANAGER_DIR/etc/ossec.conf" ]; then
  echo "Recovered ossec.conf not found at $HOST_MANAGER_DIR/etc/ossec.conf"
  echo "Trying to copy from existing/failed manager container if present..."

  mkdir -p "$HOST_MANAGER_DIR/etc"
  docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$HOST_MANAGER_DIR/etc/ossec.conf" 2>/dev/null || true
fi

if [ ! -f "$HOST_MANAGER_DIR/etc/ossec.conf" ]; then
  echo "ERROR: No recovered ossec.conf available."
  echo "Expected: $HOST_MANAGER_DIR/etc/ossec.conf"
  exit 1
fi

python3 - "$HOST_MANAGER_DIR/etc/ossec.conf" <<'PY'
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
if root.tag != "ossec_config":
    raise SystemExit("Invalid ossec.conf root")
print("ossec.conf XML is valid.")
PY

cp "$HOST_MANAGER_DIR/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.used"

echo
echo "=== 5. Remove failed/partial Wazuh Manager container ==="
docker inspect "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.inspect.before-remove.json" 2>/dev/null || true
docker logs --tail 200 "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.logs.before-remove.txt" 2>&1 || true
docker rm -f "$MANAGER_CONTAINER" 2>/dev/null || true

echo
echo "=== 6. Build safe port mapping list ==="

PORT_ARGS=()

port_free_tcp() {
  local port="$1"
  if sudo ss -lntup 2>/dev/null | grep -qE "[:.]${port}[[:space:]]"; then
    return 1
  fi
  return 0
}

port_free_udp() {
  local port="$1"
  if sudo ss -lnup 2>/dev/null | grep -qE "[:.]${port}[[:space:]]"; then
    return 1
  fi
  return 0
}

if port_free_tcp 55000; then
  PORT_ARGS+=("-p" "127.0.0.1:55000:55000")
  echo "Will bind host API port 55000."
else
  echo "Skipping host API port 55000 because it is busy."
fi

if port_free_tcp 1514; then
  PORT_ARGS+=("-p" "127.0.0.1:1514:1514/tcp")
  echo "Will bind host agent port 1514/tcp."
else
  echo "Skipping host agent port 1514/tcp because it is busy."
fi

if port_free_tcp 1515; then
  PORT_ARGS+=("-p" "127.0.0.1:1515:1515/tcp")
  echo "Will bind host enrollment port 1515/tcp."
else
  echo "Skipping host enrollment port 1515/tcp because it is busy."
fi

if port_free_udp 514; then
  PORT_ARGS+=("-p" "127.0.0.1:514:514/udp")
  echo "Will bind host syslog port 514/udp."
else
  echo "Skipping host syslog port 514/udp because it is busy."
fi

echo
echo "Port args:"
printf '%q ' "${PORT_ARGS[@]}"
echo

echo
echo "=== 7. Recreate Wazuh Manager on correct Docker network ==="

docker run -d \
  --name "$MANAGER_CONTAINER" \
  --network "$TARGET_NETWORK" \
  --restart unless-stopped \
  "${PORT_ARGS[@]}" \
  -v "$PWD/$HOST_MANAGER_DIR/etc/ossec.conf:/var/ossec/etc/ossec.conf:rw" \
  "$MANAGER_IMAGE"

echo "Waiting for manager startup..."
sleep 90

echo
echo "=== 8. Verify manager Docker network/IP ==="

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
  echo "ERROR: Manager still has no Docker IP."
  docker inspect "$MANAGER_CONTAINER" --format 'NetworkMode={{.HostConfig.NetworkMode}}'
  exit 1
fi

echo
echo "=== 9. Verify Wazuh services and API inside manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- ports inside manager ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- API local check ---"
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
if [ -n "$PY" ]; then
  "$PY" - <<PYCODE
import ssl, urllib.request
ctx = ssl._create_unverified_context()
try:
    r = urllib.request.urlopen("https://127.0.0.1:55000/", context=ctx, timeout=8)
    print("LOCAL_API_HTTP=%s" % r.status)
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("LOCAL_API_HTTP=401")
    else:
        print("LOCAL_API_ERROR=%s" % msg)
PYCODE
fi

echo
echo "--- recent errors ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|wazuh-db|wazuh-apid" /var/ossec/logs/ossec.log 2>/dev/null | tail -80 || true
' | tee "$BACKUP_DIR/manager-status-after-recreate.txt" || true

echo
echo "=== 10. Verify manager API from another container on Docker network ==="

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
for host in ["cybersoc-wazuh-manager-1", "'"$MANAGER_IP"'"]:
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

echo
echo "=== 11. Host API check, only if port 55000 was bound ==="

HOST_CODE="$(curl -k -s -o /tmp/wazuh-manager-api-skip-busy.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API HTTP $HOST_CODE"
cat /tmp/wazuh-manager-api-skip-busy.out 2>/dev/null || true
echo

echo
echo "=== 12. Restart dashboard if present ==="
if docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  docker restart "$DASHBOARD_CONTAINER" || true
fi

echo
echo "=== 13. Final Wazuh container status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if echo "$NET_TEST" | grep -Eq 'HTTP (200|401)'; then
  echo "SUCCESS: Wazuh Manager is reachable on Docker network."
  echo
  echo "Next run:"
  echo "  ./fix-wazuh-api-offline-final.sh"
else
  echo "PARTIAL/FAIL: Wazuh Manager recreated but Docker-network API reachability was not confirmed."
  echo "Paste:"
  echo "  docker logs --tail 250 $MANAGER_CONTAINER"
fi
echo
echo "Note:"
echo "It is acceptable if host 127.0.0.1:1514 was skipped. Dashboard only needs Docker-network access to 55000."
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
