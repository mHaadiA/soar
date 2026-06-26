#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-api-rbac-reset-$TS"
SECRET_DIR="secrets"
mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$SECRET_DIR"

LOG="$OUT_DIR/wazuh-api-rbac-reset-$TS.log"
LATEST="$OUT_DIR/wazuh-api-rbac-reset-latest.log"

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

RBAC_DB="/var/ossec/api/configuration/security/rbac.db"

echo "============================================================"
echo "Reset Wazuh API user in rbac.db and force Dashboard config"
echo "============================================================"

echo
echo "=== 1. Verify Manager/API ==="

docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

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
echo "=== 2. Backup rbac.db ==="

docker exec "$MANAGER_CONTAINER" sh -lc "[ -f '$RBAC_DB' ]" || {
  echo "ERROR: $RBAC_DB not found"
  docker exec "$MANAGER_CONTAINER" sh -lc 'find /var/ossec/api/configuration -maxdepth 5 -type f -print 2>/dev/null | sort'
  exit 1
}

docker cp "$MANAGER_CONTAINER:$RBAC_DB" "$BACKUP_DIR/rbac.db.before-reset"

echo
echo "=== 3. Inspect and reset API user password in rbac.db ==="

docker exec \
  -e API_USER="$API_USER" \
  -e NEW_PASS="$NEW_PASS" \
  -e RBAC_DB="$RBAC_DB" \
  "$MANAGER_CONTAINER" sh -lc '
set -e

PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"

"$PY" - <<PYCODE
import os
import sqlite3
from pathlib import Path

try:
    import bcrypt
except Exception as e:
    raise SystemExit(f"ERROR: bcrypt module not available: {e}")

api_user = os.environ["API_USER"]
new_pass = os.environ["NEW_PASS"]
db_path = Path(os.environ["RBAC_DB"])

conn = sqlite3.connect(str(db_path))
cur = conn.cursor()

tables = [r[0] for r in cur.execute("select name from sqlite_master where type='\''table'\'' order by name").fetchall()]
print("Tables:", ", ".join(tables))

target = None

for table in tables:
    cols_info = cur.execute(f"pragma table_info({table})").fetchall()
    cols = [c[1] for c in cols_info]
    lower = {c.lower(): c for c in cols}

    user_col = None
    pass_col = None

    for candidate in ["username", "user", "name"]:
        if candidate in lower:
            user_col = lower[candidate]
            break

    for candidate in ["password", "hash", "password_hash"]:
        if candidate in lower:
            pass_col = lower[candidate]
            break

    if not user_col or not pass_col:
        continue

    try:
        rows = cur.execute(f"select {user_col} from {table}").fetchall()
        usernames = [str(r[0]) for r in rows]
        print(f"Candidate table {table}: users={usernames}")
        if api_user in usernames:
            target = (table, user_col, pass_col)
            break
    except Exception as e:
        print(f"Skipping {table}: {e}")

if not target:
    raise SystemExit(f"ERROR: Could not find API user {api_user} in rbac.db. Inspect candidate table output above.")

table, user_col, pass_col = target
new_hash = bcrypt.hashpw(new_pass.encode(), bcrypt.gensalt()).decode()

cur.execute(
    f"update {table} set {pass_col}=? where {user_col}=?",
    (new_hash, api_user)
)

if cur.rowcount < 1:
    raise SystemExit(f"ERROR: No rows updated for {api_user}")

conn.commit()
conn.close()

print(f"Updated password hash for {api_user} in {table}.{pass_col}")
PYCODE

chown wazuh:wazuh "$RBAC_DB" 2>/dev/null || chown root:wazuh "$RBAC_DB" 2>/dev/null || true
chmod 660 "$RBAC_DB" 2>/dev/null || chmod 640 "$RBAC_DB" 2>/dev/null || true
'

echo
echo "=== 4. Restart Wazuh services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 45
/var/ossec/bin/wazuh-control status 2>/dev/null || true
' | tee "$BACKUP_DIR/status-after-rbac-reset.txt" || true

echo
echo "=== 5. Test reset API credential ==="

AUTH_TEST="$(
docker exec \
  -e WAZUH_USER="$API_USER" \
  -e WAZUH_PASS="$NEW_PASS" \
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

echo "$AUTH_TEST"

if ! echo "$AUTH_TEST" | grep -q "AUTH_HTTP=200"; then
  echo "ERROR: New API credential did not authenticate. Restoring RBAC DB backup."
  docker cp "$BACKUP_DIR/rbac.db.before-reset" "$MANAGER_CONTAINER:$RBAC_DB"
  docker exec "$MANAGER_CONTAINER" sh -lc '/var/ossec/bin/wazuh-control restart' || true
  exit 1
fi

echo "PASS: New API credential works."

echo
echo "=== 6. Save credential locally on server only ==="

cat > "$SECRET_FILE" <<SECRET
Username: $API_USER
Password: $NEW_PASS
API URL for Dashboard: https://cybersoc-wazuh-manager-1:55000
SECRET

chmod 600 "$SECRET_FILE"

echo "Credential saved locally:"
echo "$SECRET_FILE"
echo "Password not printed."

echo
echo "=== 7. Write corrected Dashboard wazuh.yml ==="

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
echo "=== 8. Recreate Wazuh Dashboard ==="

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
echo "=== 9. Verify Dashboard config and API connectivity ==="

docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- actual wazuh.yml ---"
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml

echo
echo "--- old IP search ---"
grep -Rni "172.18.0.10" /usr/share/wazuh-dashboard/data/wazuh 2>/dev/null || true
' | tee "$BACKUP_DIR/dashboard-config-after.txt" || true

DASH_TEST="$(
docker exec \
  -e WAZUH_HOST="cybersoc-wazuh-manager-1" \
  -e WAZUH_USER="$API_USER" \
  -e WAZUH_PASS="$NEW_PASS" \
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

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-after-rbac-reset.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-after-rbac-reset.out || true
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
echo "Credential saved locally:"
echo "$SECRET_FILE"
echo
echo "To view it on the server:"
echo "sudo cat $SECRET_FILE"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
