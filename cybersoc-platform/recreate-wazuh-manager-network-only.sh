#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-manager-network-only-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-manager-network-only-$TS.log"
LATEST="$OUT_DIR/wazuh-manager-network-only-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
MANAGER_IMAGE="wazuh/wazuh-manager:4.7.0"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
TARGET_NETWORK="cybersoc-platform_cybersoc-network"
HOST_MANAGER_DIR="wazuh-manager-recovered"

OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"
DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"

echo "============================================================"
echo "Recreate Wazuh Manager with Docker-network only"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers and busy ports ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

echo
echo "--- Busy Wazuh host ports ---"
sudo ss -lntup 2>/dev/null | grep -E ':1514|:1515|:55000' || true
sudo ss -lnup 2>/dev/null | grep -E ':514' || true

echo
echo "=== 2. Validate target network and recovered ossec.conf ==="

docker network inspect "$TARGET_NETWORK" >/dev/null

if [ ! -f "$HOST_MANAGER_DIR/etc/ossec.conf" ]; then
  echo "ERROR: Missing $HOST_MANAGER_DIR/etc/ossec.conf"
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
echo "=== 3. Remove failed/partial manager container ==="
docker inspect "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.inspect.before-remove.json" 2>/dev/null || true
docker logs --tail 200 "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.logs.before-remove.txt" 2>&1 || true
docker rm -f "$MANAGER_CONTAINER" 2>/dev/null || true

echo
echo "=== 4. Recreate Wazuh Manager with NO host port bindings ==="

docker run -d \
  --name "$MANAGER_CONTAINER" \
  --network "$TARGET_NETWORK" \
  --restart unless-stopped \
  -v "$PWD/$HOST_MANAGER_DIR/etc/ossec.conf:/var/ossec/etc/ossec.conf:rw" \
  "$MANAGER_IMAGE"

echo "Waiting for manager startup..."
sleep 90

echo
echo "=== 5. Verify manager network/IP ==="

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
  echo "ERROR: Manager has no Docker IP."
  docker inspect "$MANAGER_CONTAINER" --format 'NetworkMode={{.HostConfig.NetworkMode}}'
  exit 1
fi

echo
echo "=== 6. Verify Wazuh services and API inside manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
echo "--- wazuh-control status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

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
echo "=== 7. Verify Wazuh API from Docker network ==="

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

if ! echo "$NET_TEST" | grep -Eq 'HTTP (200|401)'; then
  echo "ERROR: Manager API is not reachable on Docker network."
  docker logs --tail 250 "$MANAGER_CONTAINER"
  exit 1
fi

echo "PASS: Manager API reachable on Docker network."

echo
echo "=== 8. Find working Wazuh API credentials ==="

CANDIDATES="/tmp/wazuh-api-candidates-network-only.txt"
: > "$CANDIDATES"

add_candidate() {
  local user="$1"
  local pass="$2"
  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES"
  fi
}

CURRENT_USER=""
CURRENT_PASS=""

if [ -f "$WAZUH_CFG" ]; then
  CURRENT_USER="$(awk '/username:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
  CURRENT_PASS="$(awk '/password:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

add_candidate "${API_USERNAME:-}" "${API_PASSWORD:-}"
add_candidate "${WAZUH_API_USERNAME:-}" "${WAZUH_API_PASSWORD:-}"
add_candidate "$CURRENT_USER" "$CURRENT_PASS"
add_candidate "wazuh-wui" "MyS3cr37P450r.*-"
add_candidate "wazuh-wui" "wazuh-wui"
add_candidate "wazuh" "wazuh"

for f in .env .env.production backend/.env wazuh.env docker-compose*.yml wazuh*.yml "$WAZUH_CFG"; do
  [ -f "$f" ] || continue

  grep -E "API_USERNAME|API_PASSWORD|WAZUH_API_USERNAME|WAZUH_API_PASSWORD|username:|password:" "$f" 2>/dev/null \
    | sed -E 's/^[[:space:]-]*//; s/export //; s/[[:space:]]+#.*$//' \
    | awk '
      BEGIN { u="" }
      /USERNAME|username:/ {
        split($0,a,/[:=]/);
        u=a[2];
        gsub(/^[ \t"'\''"]+|[ \t"'\''"]+$/, "", u);
      }
      /PASSWORD|password:/ {
        split($0,a,/[:=]/);
        p=a[2];
        gsub(/^[ \t"'\''"]+|[ \t"'\''"]+$/, "", p);
        if (u != "" && p != "") print u ":" p;
      }
    ' >> "$CANDIDATES" || true
done

sort -u "$CANDIDATES" -o "$CANDIDATES"

API_USER_OK=""
API_PASS_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  RESULT="$(
    docker exec \
      -e WAZUH_USER="$user" \
      -e WAZUH_PASS="$pass" \
      "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import os, ssl, base64, urllib.request
ctx = ssl._create_unverified_context()
user = os.environ.get("WAZUH_USER")
password = os.environ.get("WAZUH_PASS")
token = base64.b64encode(("%s:%s" % (user,password)).encode()).decode()
req = urllib.request.Request("https://127.0.0.1:55000/security/user/authenticate", headers={"Authorization":"Basic " + token})
try:
    r = urllib.request.urlopen(req, context=ctx, timeout=8)
    print("AUTH_HTTP=%s" % r.status)
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("AUTH_HTTP=401")
    else:
        print("AUTH_ERROR=%s" % msg)
PYCODE
'
  )"

  if echo "$RESULT" | grep -q 'AUTH_HTTP=200'; then
    echo "Tried API user '$user': HTTP 200"
    API_USER_OK="$user"
    API_PASS_OK="$pass"
    break
  else
    echo "Tried API user '$user': not accepted"
  fi
done < "$CANDIDATES"

if [ -z "$API_USER_OK" ]; then
  echo "ERROR: Wazuh API reachable, but credentials were not accepted."
  echo "Rerun with correct credentials:"
  echo "API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./recreate-wazuh-manager-network-only.sh"
  exit 1
fi

echo "PASS: Working API user found: $API_USER_OK"
echo "Password not printed."

echo
echo "=== 9. Write dashboard wazuh.yml ==="

mkdir -p "$(dirname "$WAZUH_CFG")"
[ -f "$WAZUH_CFG" ] && cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.bak"
[ -f "$OPENSEARCH_CFG" ] && cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"

cat > "$WAZUH_CFG" <<YAML
hosts:
  - default:
      url: https://cybersoc-wazuh-manager-1
      port: 55000
      username: "$API_USER_OK"
      password: "$API_PASS_OK"
      run_as: false

pattern: wazuh-alerts-*
checks.pattern: true
checks.template: true
checks.api: true
checks.setup: true
checks.metaFields: true
timeout: 20000
api.selector: true
ip.selector: true
wazuh.monitoring.enabled: true
wazuh.monitoring.frequency: 900
wazuh.monitoring.shards: 2
wazuh.monitoring.replicas: 0
wazuh.monitoring.creation: d
wazuh.monitoring.pattern: wazuh-monitoring-*
cron.statistics.status: true
YAML

sed -E 's/(password:[[:space:]]*).*/\1"****"/' "$WAZUH_CFG"

echo
echo "=== 10. Recreate dashboard on same network ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$TARGET_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/$OPENSEARCH_CFG:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/$WAZUH_CFG:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  "$DASHBOARD_IMAGE"

echo "Waiting for dashboard startup..."
sleep 75

echo
echo "=== 11. Test dashboard-to-manager API ==="

DASH_TEST="$(
docker exec \
  -e WAZUH_HOST="cybersoc-wazuh-manager-1" \
  -e WAZUH_USER="$API_USER_OK" \
  -e WAZUH_PASS="$API_PASS_OK" \
  "$DASHBOARD_CONTAINER" bash -lc '
NODE_BIN="$(command -v node 2>/dev/null || true)"
if [ -z "$NODE_BIN" ] && [ -x /usr/share/wazuh-dashboard/node/bin/node ]; then
  NODE_BIN="/usr/share/wazuh-dashboard/node/bin/node"
fi

"$NODE_BIN" << "NODE"
const https = require("https");
const dns = require("dns");

const host = process.env.WAZUH_HOST;
const user = process.env.WAZUH_USER;
const pass = process.env.WAZUH_PASS;

function basic(u, p) {
  return Buffer.from(`${u}:${p}`).toString("base64");
}

function req(path) {
  return new Promise((resolve) => {
    const r = https.request({
      hostname: host,
      port: 55000,
      path,
      method: "GET",
      rejectUnauthorized: false,
      headers: {
        Authorization: `Basic ${basic(user, pass)}`,
        Accept: "application/json"
      },
      timeout: 8000
    }, (res) => {
      let body = "";
      res.on("data", d => body += d.toString());
      res.on("end", () => resolve({status: res.statusCode, body}));
    });
    r.on("timeout", () => r.destroy(new Error("timeout")));
    r.on("error", e => resolve({status: 0, error: e.message}));
    r.end();
  });
}

dns.lookup(host, async (err, address) => {
  console.log(`DNS=${err ? "FAIL:" + err.message : address}`);
  const auth = await req("/security/user/authenticate");
  console.log(`AUTH_HTTP=${auth.status}`);
  if (auth.error) console.log(`AUTH_ERROR=${auth.error}`);
  if (auth.body) console.log(`AUTH_BODY=${auth.body.slice(0, 160).replace(/\n/g, " ")}`);
});
NODE
'
)"

echo "$DASH_TEST"

if ! echo "$DASH_TEST" | grep -q "AUTH_HTTP=200"; then
  echo "ERROR: Dashboard cannot authenticate to manager API."
  exit 1
fi

echo
echo "=== 12. Dashboard route and logs ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-network-only.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-network-only.out || true
echo

docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api" || true

echo
echo "=== 13. Final containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|dashboard|indexer' || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "SUCCESS: Wazuh Manager and Dashboard API wiring completed."
echo
echo "Open:"
echo "http://10.50.35.186:5601/"
echo
echo "Expected API status:"
echo "default  https://cybersoc-wazuh-manager-1  55000  Online"
echo
echo "Note: Host 55000 does not need to be exposed. Dashboard uses Docker network."
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
