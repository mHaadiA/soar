#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-dashboard-api-force-fix-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-dashboard-api-force-fix-$TS.log"
LATEST="$OUT_DIR/wazuh-dashboard-api-force-fix-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"

DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

TARGET_NETWORK="cybersoc-platform_cybersoc-network"

echo "============================================================"
echo "Force fix Wazuh Dashboard API configuration"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify manager is on Docker network ==="

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

MANAGER_NETWORKS="$(docker inspect "$MANAGER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null || true)"
MANAGER_IP="$(docker inspect "$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' 2>/dev/null | head -n 1 || true)"

echo "Manager networks:"
echo "${MANAGER_NETWORKS:-none}"
echo "Manager IP: ${MANAGER_IP:-none}"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Manager has no Docker IP. Recreate manager network-only first."
  exit 1
fi

echo
echo "=== 3. Show current dashboard wazuh.yml files before fix ==="

if docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  docker exec "$DASHBOARD_CONTAINER" sh -lc '
    echo "--- find wazuh.yml ---"
    find /usr/share/wazuh-dashboard -path "*wazuh.yml" -type f 2>/dev/null | sort || true

    echo
    echo "--- grep old API hosts ---"
    grep -Rni "172.18.0.10\|cybersoc-wazuh-manager-1\|55000" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null || true
  ' | tee "$BACKUP_DIR/dashboard-current-wazuh-config.txt" || true
fi

echo
echo "=== 4. Prepare working API credentials ==="

mkdir -p "$(dirname "$WAZUH_CFG")"

CURRENT_USER=""
CURRENT_PASS=""

if [ -f "$WAZUH_CFG" ]; then
  cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.host.before.bak"
  CURRENT_USER="$(awk '/username:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
  CURRENT_PASS="$(awk '/password:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

if [ -z "$CURRENT_USER" ] && docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  CURRENT_USER="$(docker exec "$DASHBOARD_CONTAINER" sh -lc "awk '/username:/ {print \$2; exit}' /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

if [ -z "$CURRENT_PASS" ] && docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  CURRENT_PASS="$(docker exec "$DASHBOARD_CONTAINER" sh -lc "awk '/password:/ {print \$2; exit}' /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

CANDIDATES="/tmp/wazuh-api-force-candidates.txt"
: > "$CANDIDATES"

add_candidate() {
  local user="$1"
  local pass="$2"
  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES"
  fi
}

add_candidate "${API_USERNAME:-}" "${API_PASSWORD:-}"
add_candidate "${WAZUH_API_USERNAME:-}" "${WAZUH_API_PASSWORD:-}"
add_candidate "$CURRENT_USER" "$CURRENT_PASS"
add_candidate "wazuh-wui" "MyS3cr37P450r.*-"
add_candidate "wazuh-wui" "wazuh-wui"
add_candidate "wazuh" "wazuh"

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
[ -n "$PY" ] || exit 0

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
    echo "Working API user found: $user"
    API_USER_OK="$user"
    API_PASS_OK="$pass"
    break
  else
    echo "Tried API user '$user': not accepted"
  fi
done < "$CANDIDATES"

if [ -z "$API_USER_OK" ]; then
  echo "ERROR: Could not find working Wazuh API credentials."
  echo "Rerun with:"
  echo "API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./force-fix-wazuh-dashboard-api-config.sh"
  exit 1
fi

echo "Password not printed."

echo
echo "=== 5. Write corrected host wazuh.yml ==="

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

echo "Masked host wazuh.yml:"
sed -E 's/(password:[[:space:]]*).*/\1"****"/' "$WAZUH_CFG"

echo
echo "=== 6. Force recreate dashboard with corrected config ==="

[ -f "$OPENSEARCH_CFG" ] || {
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
}

cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$TARGET_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/$OPENSEARCH_CFG:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/$WAZUH_CFG:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:rw" \
  "$DASHBOARD_IMAGE"

echo "Waiting for dashboard startup..."
sleep 75

echo
echo "=== 7. Verify actual wazuh.yml inside running dashboard ==="

docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- actual mounted wazuh.yml ---"
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml

echo
echo "--- search old IP in dashboard data path ---"
grep -Rni "172.18.0.10" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null || true
' | tee "$BACKUP_DIR/dashboard-wazuh-config-after.txt" || true

if docker exec "$DASHBOARD_CONTAINER" sh -lc 'grep -Rni "172.18.0.10" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null' >/tmp/old-wazuh-api-ip.txt 2>/dev/null; then
  if [ -s /tmp/old-wazuh-api-ip.txt ]; then
    echo
    echo "WARNING: Old IP still appears in dashboard data files:"
    cat /tmp/old-wazuh-api-ip.txt
  fi
fi

echo
echo "=== 8. Test dashboard container to manager API ==="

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

[ -n "$NODE_BIN" ] || { echo "NODE_MISSING"; exit 0; }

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
echo "=== 9. Dashboard route and important logs ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-force-api-config.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-force-api-config.out || true
echo

docker logs --tail 400 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api|172.18.0.10" || true

echo
echo "=== 10. Final instruction ==="
echo "Open Wazuh Dashboard in a private/incognito window:"
echo "http://10.50.35.186:5601/"
echo
echo "Then go to Settings -> API configuration."
echo
echo "If it still shows 172.18.0.10, click the API row, delete it if possible, then add:"
echo "ID: default"
echo "URL: https://cybersoc-wazuh-manager-1"
echo "Port: 55000"
echo "Username: $API_USER_OK"
echo "Password: same password from wazuh.yml"
echo "Run as: false"
echo
echo "Do not paste the password in chat."

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed force API config fix."
echo "Expected API config:"
echo "default  https://cybersoc-wazuh-manager-1  55000  Online"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
