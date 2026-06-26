#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-dashboard-api-connectivity-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-dashboard-api-connectivity-$TS.log"
LATEST="$OUT_DIR/wazuh-dashboard-api-connectivity-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

echo "============================================================"
echo "Fix Wazuh Dashboard -> Wazuh Manager API connectivity"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Check Wazuh Manager service status ==="
docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control status 2>/dev/null || true
' || true

echo
echo "=== 3. Detect networks and IPs ==="

INDEXER_NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

MANAGER_NETWORK="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' \
  | head -n 1
)"

echo "Indexer network: $INDEXER_NETWORK"
echo "Manager network: $MANAGER_NETWORK"
echo "Manager IP: $MANAGER_IP"

if [ -z "$INDEXER_NETWORK" ] || [ -z "$MANAGER_NETWORK" ] || [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect network/IP."
  exit 1
fi

echo
echo "=== 4. Test Wazuh API from inside manager container ==="

MANAGER_LOCAL_TEST="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
python3 - <<PY 2>/dev/null || python - <<PY 2>/dev/null || true
import ssl, urllib.request
ctx = ssl._create_unverified_context()
try:
    r = urllib.request.urlopen("https://127.0.0.1:55000/", context=ctx, timeout=8)
    print("LOCAL_API_HTTP=%s" % r.status)
    print(r.read(200).decode(errors="ignore"))
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("LOCAL_API_HTTP=401")
        print("Unauthorized expected")
    else:
        print("LOCAL_API_ERROR=%s" % msg)
PY
'
)"

echo "$MANAGER_LOCAL_TEST"

if ! echo "$MANAGER_LOCAL_TEST" | grep -Eq 'LOCAL_API_HTTP=(200|401)'; then
  echo
  echo "ERROR: Wazuh API is not reachable even inside the manager container."
  echo "Paste:"
  echo "docker logs --tail 250 $MANAGER_CONTAINER"
  exit 1
fi

echo "PASS: Wazuh API is running inside manager."

echo
echo "=== 5. Read current Wazuh API credential candidates ==="

mkdir -p "$(dirname "$WAZUH_CFG")"

[ -f "$OPENSEARCH_CFG" ] || {
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
}

[ -f "$OPENSEARCH_CFG" ] && cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"
[ -f "$WAZUH_CFG" ] && cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.bak"

CURRENT_USER=""
CURRENT_PASS=""

if [ -f "$WAZUH_CFG" ]; then
  CURRENT_USER="$(awk '/username:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
  CURRENT_PASS="$(awk '/password:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

CANDIDATES="/tmp/wazuh-api-candidates-connectivity.txt"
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

echo "Credential candidates prepared. Secrets are not printed."

echo
echo "=== 6. Test API credentials inside manager container ==="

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
python3 - <<PY 2>/dev/null || python - <<PY 2>/dev/null || true
import os, ssl, base64, urllib.request
ctx = ssl._create_unverified_context()
user = os.environ.get("WAZUH_USER")
password = os.environ.get("WAZUH_PASS")
token = base64.b64encode(("%s:%s" % (user,password)).encode()).decode()
req = urllib.request.Request("https://127.0.0.1:55000/security/user/authenticate", headers={"Authorization":"Basic " + token})
try:
    r = urllib.request.urlopen(req, context=ctx, timeout=8)
    print("AUTH_HTTP=%s" % r.status)
    print(r.read(120).decode(errors="ignore"))
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("AUTH_HTTP=401")
    else:
        print("AUTH_ERROR=%s" % msg)
PY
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
  echo
  echo "ERROR: Wazuh API is running, but no tested API credential worked."
  echo "Do not paste passwords. Rerun with:"
  echo "API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./fix-wazuh-dashboard-api-connectivity-after-manager-recovery.sh"
  exit 1
fi

echo "PASS: Working API user found: $API_USER_OK"
echo "Password not printed."

echo
echo "=== 7. Recreate dashboard connected to both indexer and manager networks ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$INDEXER_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/$OPENSEARCH_CFG:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  "$DASHBOARD_IMAGE"

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
fi

sleep 8

echo
echo "=== 8. Test dashboard container can reach manager API ==="

test_from_dashboard() {
  local host="$1"
  local user="$2"
  local pass="$3"

  docker exec \
    -e WAZUH_HOST="$host" \
    -e WAZUH_USER="$user" \
    -e WAZUH_PASS="$pass" \
    "$DASHBOARD_CONTAINER" bash -lc '
NODE_BIN="$(command -v node 2>/dev/null || true)"
if [ -z "$NODE_BIN" ] && [ -x /usr/share/wazuh-dashboard/node/bin/node ]; then
  NODE_BIN="/usr/share/wazuh-dashboard/node/bin/node"
fi

if [ -z "$NODE_BIN" ]; then
  echo "NODE_MISSING"
  exit 0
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
}

echo "--- Test dashboard -> manager container DNS: $MANAGER_CONTAINER ---"
DNS_TEST="$(test_from_dashboard "$MANAGER_CONTAINER" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$DNS_TEST"

echo
echo "--- Test dashboard -> manager IP: $MANAGER_IP ---"
IP_TEST="$(test_from_dashboard "$MANAGER_IP" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$IP_TEST"

SELECTED_HOST=""

if echo "$DNS_TEST" | grep -q "AUTH_HTTP=200"; then
  SELECTED_HOST="$MANAGER_CONTAINER"
elif echo "$IP_TEST" | grep -q "AUTH_HTTP=200"; then
  SELECTED_HOST="$MANAGER_IP"
fi

if [ -z "$SELECTED_HOST" ]; then
  echo
  echo "ERROR: Dashboard container still cannot authenticate to manager API."
  echo "DNS test:"
  echo "$DNS_TEST"
  echo "IP test:"
  echo "$IP_TEST"
  exit 1
fi

echo "PASS: Dashboard can authenticate to Wazuh API using: $SELECTED_HOST"

echo
echo "=== 9. Write final wazuh.yml ==="

cat > "$WAZUH_CFG" <<YAML
hosts:
  - default:
      url: https://$SELECTED_HOST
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

echo "Masked wazuh.yml:"
sed -E 's/(password:[[:space:]]*).*/\1"****"/' "$WAZUH_CFG"

echo
echo "=== 10. Recreate dashboard with final wazuh.yml mounted ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$INDEXER_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/$OPENSEARCH_CFG:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/$WAZUH_CFG:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  "$DASHBOARD_IMAGE"

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
fi

docker restart "$DASHBOARD_CONTAINER"

echo "Waiting for dashboard startup..."
sleep 75

echo
echo "=== 11. Verify dashboard and final API reachability ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-after-api-connectivity.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 400 /tmp/wazuh-dashboard-after-api-connectivity.out || true
echo

FINAL_TEST="$(test_from_dashboard "$SELECTED_HOST" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$FINAL_TEST"

if ! echo "$FINAL_TEST" | grep -q "AUTH_HTTP=200"; then
  echo "ERROR: Final dashboard-to-API test failed."
  exit 1
fi

echo
echo "=== 12. Optional: restore host 127.0.0.1:55000 reachability if Docker port is missing ==="

HOST_CODE="$(curl -k -s -o /tmp/host-wazuh-api-final.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> 127.0.0.1:55000 HTTP $HOST_CODE"

if [ "$HOST_CODE" = "000" ]; then
  echo "Host port 55000 is not exposed. Dashboard can still work through Docker network."
  echo "Skipping host proxy by default to avoid adding background processes."
else
  echo "Host API port is reachable."
fi

echo
echo "=== 13. Important dashboard logs ==="

docker logs --tail 400 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Open Wazuh Dashboard:"
echo "http://10.50.35.186:5601/"
echo
echo "Then go to:"
echo "Settings -> API configuration -> Check connection"
echo
echo "Expected:"
echo "default  https://$SELECTED_HOST  55000  Online"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
