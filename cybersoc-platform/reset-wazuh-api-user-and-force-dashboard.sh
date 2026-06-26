#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-api-user-reset-$TS"
SECRET_DIR="secrets"
mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$SECRET_DIR"

LOG="$OUT_DIR/wazuh-api-user-reset-$TS.log"
LATEST="$OUT_DIR/wazuh-api-user-reset-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"

TARGET_NETWORK="cybersoc-platform_cybersoc-network"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

API_USER="${API_USERNAME:-wazuh-wui}"
NEW_PASS="${NEW_WAZUH_API_PASSWORD:-CyberSOC-Wazuh-Api-${TS}!}"

SECRET_FILE="$SECRET_DIR/wazuh-api-${API_USER}-password-latest.txt"

echo "============================================================"
echo "Reset Wazuh API user and force Dashboard API config"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify manager container/network ==="

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Manager is not running: $MANAGER_CONTAINER"
  exit 1
fi

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

MANAGER_NETWORKS="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null || true
)"

echo "Manager networks:"
echo "${MANAGER_NETWORKS:-none}"
echo "Manager IP: ${MANAGER_IP:-none}"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Manager has no Docker network/IP."
  echo "Run the network-only manager recreate first, then rerun this script."
  exit 1
fi

echo
echo "=== 3. Verify Wazuh API is running inside manager ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

if [ -z "$PY" ]; then
  echo "ERROR: Python not found in manager."
  exit 1
fi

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
' | tee "$BACKUP_DIR/manager-api-local-check.txt"

if ! grep -Eq 'LOCAL_API_HTTP=(200|401)' "$BACKUP_DIR/manager-api-local-check.txt"; then
  echo "ERROR: Wazuh API is not reachable inside manager."
  exit 1
fi

echo
echo "=== 4. Locate Wazuh API users file ==="

USERS_FILE="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
for f in \
  /var/ossec/api/configuration/security/users.yaml \
  /var/ossec/api/configuration/security/users.yml \
  /var/ossec/api/configuration/security/users.json
do
  if [ -f "$f" ]; then
    echo "$f"
    exit 0
  fi
done

find /var/ossec/api/configuration -type f 2>/dev/null | grep -Ei "users\.(yaml|yml|json)$" | head -n 1
'
)"

if [ -z "$USERS_FILE" ]; then
  echo "ERROR: Could not locate Wazuh API users file."
  docker exec "$MANAGER_CONTAINER" sh -lc 'find /var/ossec/api/configuration -maxdepth 4 -type f -print 2>/dev/null | sort'
  exit 1
fi

echo "Users file: $USERS_FILE"

docker cp "$MANAGER_CONTAINER:$USERS_FILE" "$BACKUP_DIR/users-file.before-reset"

echo
echo "=== 5. Patch API user password hash ==="

docker exec \
  -e API_USER="$API_USER" \
  -e NEW_PASS="$NEW_PASS" \
  -e USERS_FILE="$USERS_FILE" \
  "$MANAGER_CONTAINER" sh -lc '
set -e

PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
from pathlib import Path
import os
import re
import sys

try:
    import bcrypt
except Exception as e:
    raise SystemExit(f"ERROR: Python bcrypt module not available in Wazuh manager: {e}")

api_user = os.environ["API_USER"]
new_pass = os.environ["NEW_PASS"]
users_file = Path(os.environ["USERS_FILE"])

s = users_file.read_text()
original = s

new_hash = bcrypt.hashpw(new_pass.encode(), bcrypt.gensalt()).decode()

lines = s.splitlines()
changed = False

for i, line in enumerate(lines):
    if re.search(r"username:\s*[\"'']?%s[\"'']?\s*$" % re.escape(api_user), line):
        base_indent = len(line) - len(line.lstrip())
        for j in range(i + 1, min(i + 40, len(lines))):
            stripped = lines[j].strip()
            if not stripped:
                continue

            indent = len(lines[j]) - len(lines[j].lstrip())

            # Stop when next same/higher-level username block starts.
            if j > i + 1 and indent <= base_indent and "username:" in stripped:
                break

            if re.match(r"password\s*:", stripped):
                prefix = lines[j].split("password:", 1)[0]
                lines[j] = f"{prefix}password: \"{new_hash}\""
                changed = True
                break

if not changed:
    raise SystemExit(f"ERROR: Could not find username/password block for API user: {api_user}")

users_file.write_text("\n".join(lines) + "\n")
print(f"Patched password hash for API user: {api_user}")
PYCODE

chown --reference="$USERS_FILE" "$USERS_FILE" 2>/dev/null || true
chmod --reference="$USERS_FILE" "$USERS_FILE" 2>/dev/null || chmod 640 "$USERS_FILE" 2>/dev/null || true
'

echo
echo "=== 6. Restart Wazuh manager services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 25
/var/ossec/bin/wazuh-control status 2>/dev/null || true
' | tee "$BACKUP_DIR/manager-status-after-api-reset.txt" || true

echo
echo "=== 7. Test new Wazuh API credentials inside manager ==="

AUTH_TEST="$(
docker exec \
  -e WAZUH_USER="$API_USER" \
  -e WAZUH_PASS="$NEW_PASS" \
  "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import os, ssl, base64, urllib.request
ctx = ssl._create_unverified_context()
user = os.environ["WAZUH_USER"]
password = os.environ["WAZUH_PASS"]
token = base64.b64encode(("%s:%s" % (user,password)).encode()).decode()
req = urllib.request.Request("https://127.0.0.1:55000/security/user/authenticate", headers={"Authorization":"Basic " + token})
try:
    r = urllib.request.urlopen(req, context=ctx, timeout=8)
    print("AUTH_HTTP=%s" % r.status)
    print(r.read(160).decode(errors="ignore"))
except Exception as e:
    msg = str(e)
    if "HTTP Error 401" in msg:
        print("AUTH_HTTP=401")
    else:
        print("AUTH_ERROR=%s" % msg)
PYCODE
'
)"

echo "$AUTH_TEST"

if ! echo "$AUTH_TEST" | grep -q "AUTH_HTTP=200"; then
  echo "ERROR: New API credential did not authenticate."
  echo "Restoring users file backup."
  docker cp "$BACKUP_DIR/users-file.before-reset" "$MANAGER_CONTAINER:$USERS_FILE"
  docker exec "$MANAGER_CONTAINER" sh -lc '/var/ossec/bin/wazuh-control restart' || true
  exit 1
fi

echo "PASS: New Wazuh API credential works."

echo
echo "=== 8. Save password locally on server only ==="

cat > "$SECRET_FILE" <<SECRET
Username: $API_USER
Password: $NEW_PASS
API URL for Dashboard: https://cybersoc-wazuh-manager-1:55000
SECRET

chmod 600 "$SECRET_FILE"

echo "Credential saved locally:"
echo "$SECRET_FILE"
echo "Password not printed in this log."

echo
echo "=== 9. Write corrected Dashboard wazuh.yml ==="

mkdir -p "$(dirname "$WAZUH_CFG")"

[ -f "$WAZUH_CFG" ] && cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.before-reset.bak"
[ -f "$OPENSEARCH_CFG" ] || {
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
}

cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"

cat > "$WAZUH_CFG" <<YAML
hosts:
  - default:
      url: https://cybersoc-wazuh-manager-1
      port: 55000
      username: "$API_USER"
      password: "$NEW_PASS"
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
echo "=== 10. Recreate Wazuh Dashboard with corrected config ==="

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
echo "=== 11. Verify actual Dashboard config ==="

docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- actual wazuh.yml ---"
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml

echo
echo "--- old IP search ---"
grep -Rni "172.18.0.10" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null || true
' | tee "$BACKUP_DIR/dashboard-config-after-reset.txt" || true

echo
echo "=== 12. Verify Dashboard container can authenticate to Manager API ==="

DASH_TEST="$(
docker exec \
  -e WAZUH_HOST="cybersoc-wazuh-manager-1" \
  -e WAZUH_USER="$API_USER" \
  -e WAZUH_PASS="$NEW_PASS" \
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
echo "=== 13. Dashboard route and important logs ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-after-api-reset.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-after-api-reset.out || true
echo

docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api|172.18.0.10" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Open Wazuh Dashboard:"
echo "http://10.50.35.186:5601/"
echo
echo "Use private/incognito window."
echo "Expected API:"
echo "default  https://cybersoc-wazuh-manager-1  55000  Online"
echo
echo "Local credential file:"
echo "$SECRET_FILE"
echo
echo "To view it on the server:"
echo "sudo cat $SECRET_FILE"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
