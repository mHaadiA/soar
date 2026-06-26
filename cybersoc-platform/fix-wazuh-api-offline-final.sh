#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-api-offline-final-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-api-offline-final-$TS.log"
LATEST="$OUT_DIR/wazuh-api-offline-final-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

echo "============================================================"
echo "Final fix: Wazuh Dashboard API Offline"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify Wazuh Manager API from host ==="

HOST_CODE="$(curl -k -s -o /tmp/wazuh-manager-root.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Manager API / HTTP $HOST_CODE"
cat /tmp/wazuh-manager-root.out || true
echo

if [ "$HOST_CODE" != "401" ] && [ "$HOST_CODE" != "200" ]; then
  echo "ERROR: Wazuh Manager API is not reachable from host."
  echo "Check logs:"
  echo "docker logs --tail 200 $MANAGER_CONTAINER"
  exit 1
fi

echo "PASS: Manager API is reachable from host."

echo
echo "=== 3. Detect Docker networks and IPs ==="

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
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

echo "Indexer network: $INDEXER_NETWORK"
echo "Manager network: $MANAGER_NETWORK"
echo "Manager IP: $MANAGER_IP"

if [ -z "$INDEXER_NETWORK" ] || [ -z "$MANAGER_NETWORK" ] || [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Wazuh Docker network/IP."
  exit 1
fi

echo
echo "=== 4. Backup configs ==="

[ -f "$OPENSEARCH_CFG" ] || {
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
}

mkdir -p "$(dirname "$WAZUH_CFG")"

cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"

if [ -f "$WAZUH_CFG" ]; then
  cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.bak"
fi

echo
echo "=== 5. Read current API credential candidates without printing secrets ==="

CURRENT_USER=""
CURRENT_PASS=""

if [ -f "$WAZUH_CFG" ]; then
  CURRENT_USER="$(awk '/username:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
  CURRENT_PASS="$(awk '/password:/ {print $2; exit}' "$WAZUH_CFG" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
fi

CANDIDATES="/tmp/wazuh-api-candidates-final.txt"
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

echo "Prepared credential candidates. Secrets are not printed."

echo
echo "=== 6. Test API credentials from host ==="

API_USER_OK=""
API_PASS_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(curl -k -s -u "$user:$pass" -o /tmp/wazuh-api-auth-host.out -w "%{http_code}" https://127.0.0.1:55000/security/user/authenticate || true)"
  echo "Tried API user '$user' from host: HTTP $code"

  if [ "$code" = "200" ]; then
    API_USER_OK="$user"
    API_PASS_OK="$pass"
    break
  fi
done < "$CANDIDATES"

if [ -z "$API_USER_OK" ]; then
  echo
  echo "ERROR: Could not authenticate to Wazuh API from host with detected candidates."
  echo
  echo "Run again with the correct API credentials, for example:"
  echo "API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./fix-wazuh-api-offline-final.sh"
  echo
  echo "Current Wazuh API users may be checked inside manager, but do not paste passwords here."
  exit 1
fi

echo "PASS: Working API user found: $API_USER_OK"
echo "Password not printed."

echo
echo "=== 7. Ensure dashboard container can reach manager network ==="

if docker ps --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  DASH_NETWORKS="$(docker inspect "$DASHBOARD_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' || true)"

  echo "Dashboard networks before:"
  echo "$DASH_NETWORKS"

  if ! echo "$DASH_NETWORKS" | grep -qx "$MANAGER_NETWORK"; then
    echo "Connecting dashboard to manager network: $MANAGER_NETWORK"
    docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
  fi
fi

echo
echo "=== 8. Test API from inside dashboard container ==="

test_from_dashboard() {
  local host="$1"
  local user="$2"
  local pass="$3"

  docker exec \
    -e WAZUH_HOST="$host" \
    -e WAZUH_USER="$user" \
    -e WAZUH_PASS="$pass" \
    "$DASHBOARD_CONTAINER" bash -lc '
set +e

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
  if (auth.body) console.log(`AUTH_BODY=${auth.body.slice(0, 180).replace(/\n/g, " ")}`);
});
NODE
'
}

echo "--- Test with manager container DNS: $MANAGER_CONTAINER ---"
DNS_TEST_OUTPUT="$(test_from_dashboard "$MANAGER_CONTAINER" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$DNS_TEST_OUTPUT"

echo
echo "--- Test with manager container IP: $MANAGER_IP ---"
IP_TEST_OUTPUT="$(test_from_dashboard "$MANAGER_IP" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$IP_TEST_OUTPUT"

SELECTED_HOST=""

if echo "$DNS_TEST_OUTPUT" | grep -q "AUTH_HTTP=200"; then
  SELECTED_HOST="$MANAGER_CONTAINER"
elif echo "$IP_TEST_OUTPUT" | grep -q "AUTH_HTTP=200"; then
  SELECTED_HOST="$MANAGER_IP"
fi

if [ -z "$SELECTED_HOST" ]; then
  echo
  echo "ERROR: Dashboard container cannot authenticate to Wazuh API."
  echo
  echo "DNS test output:"
  echo "$DNS_TEST_OUTPUT"
  echo
  echo "IP test output:"
  echo "$IP_TEST_OUTPUT"
  echo
  echo "Likely causes:"
  echo "1. Dashboard container is not actually on the manager network."
  echo "2. Wazuh API credentials are not accepted from container."
  echo "3. Wazuh API is rejecting or timing out from Docker network."
  exit 1
fi

echo "PASS: Dashboard can authenticate to Wazuh API using host: $SELECTED_HOST"

echo
echo "=== 9. Rewrite wazuh.yml with working API host ==="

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
echo "=== 10. Recreate dashboard cleanly on both networks ==="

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
echo "=== 11. Verify dashboard and API config ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-api-final.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-api-final.out || true
echo

if grep -qi "Wazuh dashboard server is not ready yet" /tmp/wazuh-dashboard-api-final.out; then
  echo "ERROR: Dashboard still says not ready."
  exit 1
fi

echo
echo "--- Dashboard config inside container ---"
docker exec "$DASHBOARD_CONTAINER" sh -lc '
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml
' || true

echo
echo "--- Final dashboard-to-API test ---"
FINAL_TEST="$(test_from_dashboard "$SELECTED_HOST" "$API_USER_OK" "$API_PASS_OK" || true)"
echo "$FINAL_TEST"

if ! echo "$FINAL_TEST" | grep -q "AUTH_HTTP=200"; then
  echo "ERROR: Final dashboard-to-API authentication test failed."
  exit 1
fi

echo
echo "=== 12. Important dashboard logs ==="

docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed successfully."
echo
echo "Wazuh Dashboard:"
echo "http://10.50.35.186:5601/"
echo
echo "Wazuh API host configured in dashboard:"
echo "https://$SELECTED_HOST:55000"
echo
echo "Now hard refresh Wazuh Dashboard and check Settings -> API."
echo "Expected status: Online"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
