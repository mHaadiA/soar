#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-use-existing-api-password-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-use-existing-api-password-$TS.log"
LATEST="$OUT_DIR/wazuh-use-existing-api-password-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"

TARGET_NETWORK="cybersoc-platform_cybersoc-network"
OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

echo "============================================================"
echo "Use existing Wazuh API password and fix Dashboard API host"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify Manager API is running ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import ssl, urllib.request
ctx=ssl._create_unverified_context()
try:
    r=urllib.request.urlopen("https://127.0.0.1:55000/", context=ctx, timeout=8)
    print("LOCAL_API_HTTP=%s" % r.status)
except Exception as e:
    msg=str(e)
    if "HTTP Error 401" in msg:
        print("LOCAL_API_HTTP=401")
    else:
        print("LOCAL_API_ERROR=%s" % msg)
PYCODE
' | tee "$BACKUP_DIR/manager-api-check.txt"

if ! grep -Eq 'LOCAL_API_HTTP=(200|401)' "$BACKUP_DIR/manager-api-check.txt"; then
  echo "ERROR: Wazuh API is not running inside manager."
  exit 1
fi

echo
echo "=== 3. Collect existing dashboard API credentials without printing passwords ==="

CANDIDATES="/tmp/wazuh-api-existing-candidates.txt"
: > "$CANDIDATES"

extract_from_file() {
  local file="$1"
  [ -f "$file" ] || return 0

  local user
  local pass

  user="$(awk '/username:/ {print $2; exit}' "$file" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"
  pass="$(awk '/password:/ {print $2; exit}' "$file" | sed -E 's/^["'\''"]//; s/["'\''"]$//' || true)"

  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES"
  fi
}

extract_from_file "$WAZUH_CFG"

if docker ps -a --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  docker exec "$DASHBOARD_CONTAINER" sh -lc '
    cat /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null || true
  ' > "$BACKUP_DIR/wazuh.yml.from-running-dashboard" || true

  extract_from_file "$BACKUP_DIR/wazuh.yml.from-running-dashboard"
fi

# Known Wazuh defaults, tested only if present/default.
printf "%s:%s\n" "wazuh-wui" "MyS3cr37P450r.*-" >> "$CANDIDATES"
printf "%s:%s\n" "wazuh-wui" "wazuh-wui" >> "$CANDIDATES"
printf "%s:%s\n" "wazuh" "wazuh" >> "$CANDIDATES"

sort -u "$CANDIDATES" -o "$CANDIDATES"

echo "Candidate usernames:"
cut -d: -f1 "$CANDIDATES" | sort -u
echo "Passwords are not printed."

echo
echo "=== 4. Test candidate credentials against running Manager API ==="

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
ctx=ssl._create_unverified_context()
user=os.environ["WAZUH_USER"]
password=os.environ["WAZUH_PASS"]
token=base64.b64encode(("%s:%s" % (user,password)).encode()).decode()
req=urllib.request.Request("https://127.0.0.1:55000/security/user/authenticate", headers={"Authorization":"Basic "+token})
try:
    r=urllib.request.urlopen(req, context=ctx, timeout=8)
    print("AUTH_HTTP=%s" % r.status)
    print(r.read(160).decode(errors="ignore"))
except Exception as e:
    msg=str(e)
    if "HTTP Error 401" in msg:
        print("AUTH_HTTP=401")
    else:
        print("AUTH_ERROR=%s" % msg)
PYCODE
'
  )"

  if echo "$RESULT" | grep -q "AUTH_HTTP=200"; then
    echo "PASS: working API user found: $user"
    API_USER_OK="$user"
    API_PASS_OK="$pass"
    break
  else
    echo "Tried API user '$user': not accepted"
  fi
done < "$CANDIDATES"

if [ -z "$API_USER_OK" ]; then
  echo
  echo "ERROR: No existing candidate API password worked."
  echo
  echo "Next options:"
  echo "1. If you know the Wazuh API password, rerun:"
  echo "   API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./use-existing-wazuh-api-password-fix-dashboard.sh"
  echo
  echo "2. Or inspect RBAC DB password reset method separately."
  exit 1
fi

echo
echo "=== 5. Save working credential locally, not in chat ==="

SECRET_DIR="secrets"
mkdir -p "$SECRET_DIR"
SECRET_FILE="$SECRET_DIR/wazuh-api-${API_USER_OK}-existing-password-latest.txt"

cat > "$SECRET_FILE" <<SECRET
Username: $API_USER_OK
Password: $API_PASS_OK
API URL for Dashboard: https://cybersoc-wazuh-manager-1:55000
SECRET

chmod 600 "$SECRET_FILE"

echo "Saved locally:"
echo "$SECRET_FILE"
echo "Password not printed."

echo
echo "=== 6. Write corrected host wazuh.yml ==="

mkdir -p "$(dirname "$WAZUH_CFG")"

[ -f "$WAZUH_CFG" ] && cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.before.bak"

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
echo "=== 7. Recreate Wazuh Dashboard with corrected config ==="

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
echo "=== 8. Verify actual Dashboard config ==="

docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- actual wazuh.yml ---"
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml

echo
echo "--- old IP search ---"
grep -Rni "172.18.0.10" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null || true
' | tee "$BACKUP_DIR/dashboard-config-after.txt" || true

echo
echo "=== 9. Verify Dashboard container can authenticate to Manager API ==="

DASH_TEST="$(
docker exec \
  -e WAZUH_HOST="cybersoc-wazuh-manager-1" \
  -e WAZUH_USER="$API_USER_OK" \
  -e WAZUH_PASS="$API_PASS_OK" \
  "$DASHBOARD_CONTAINER" bash -lc '
NODE_BIN="$(command -v node 2>/dev/null || true)"
[ -z "$NODE_BIN" ] && [ -x /usr/share/wazuh-dashboard/node/bin/node ] && NODE_BIN="/usr/share/wazuh-dashboard/node/bin/node"
[ -n "$NODE_BIN" ] || { echo "NODE_MISSING"; exit 0; }

"$NODE_BIN" << "NODE"
const https=require("https");
const dns=require("dns");
const host=process.env.WAZUH_HOST;
const user=process.env.WAZUH_USER;
const pass=process.env.WAZUH_PASS;

function basic(u,p){return Buffer.from(`${u}:${p}`).toString("base64");}
function req(path){
  return new Promise((resolve)=>{
    const r=https.request({
      hostname:host, port:55000, path, method:"GET", rejectUnauthorized:false,
      headers:{Authorization:`Basic ${basic(user,pass)}`, Accept:"application/json"},
      timeout:8000
    },(res)=>{
      let body="";
      res.on("data",d=>body+=d.toString());
      res.on("end",()=>resolve({status:res.statusCode, body}));
    });
    r.on("timeout",()=>r.destroy(new Error("timeout")));
    r.on("error",e=>resolve({status:0,error:e.message}));
    r.end();
  });
}

dns.lookup(host, async (err,address)=>{
  console.log(`DNS=${err ? "FAIL:"+err.message : address}`);
  const auth=await req("/security/user/authenticate");
  console.log(`AUTH_HTTP=${auth.status}`);
  if(auth.error) console.log(`AUTH_ERROR=${auth.error}`);
  if(auth.body) console.log(`AUTH_BODY=${auth.body.slice(0,160).replace(/\n/g," ")}`);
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
echo "=== 10. Dashboard route and important logs ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-existing-password-fix.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-existing-password-fix.out || true
echo

docker logs --tail 300 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api|172.18.0.10" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed successfully."
echo
echo "Open Wazuh Dashboard in private/incognito:"
echo "http://10.50.35.186:5601/"
echo
echo "Expected API:"
echo "default  https://cybersoc-wazuh-manager-1  55000  Online"
echo
echo "Working credential saved locally:"
echo "$SECRET_FILE"
echo
echo "To view it on the server:"
echo "sudo cat $SECRET_FILE"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
