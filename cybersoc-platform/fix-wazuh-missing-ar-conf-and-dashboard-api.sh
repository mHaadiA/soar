#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-missing-ar-conf-fix-$TS"
SECRET_DIR="secrets"
mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$SECRET_DIR"

LOG="$OUT_DIR/wazuh-missing-ar-conf-fix-$TS.log"
LATEST="$OUT_DIR/wazuh-missing-ar-conf-fix-latest.log"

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
echo "Fix missing Wazuh ar.conf and Dashboard API"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Backup current manager config/logs ==="

docker logs --tail 300 "$MANAGER_CONTAINER" > "$BACKUP_DIR/manager.logs.before.txt" 2>&1 || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/ossec.conf" "$BACKUP_DIR/ossec.conf.before" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/shared" "$BACKUP_DIR/shared.before" 2>/dev/null || true

echo
echo "=== 3. Repair missing /var/ossec/etc/shared/ar.conf ==="

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc '
set -e

mkdir -p /var/ossec/etc/shared

if [ ! -f /var/ossec/etc/shared/ar.conf ]; then
  cat > /var/ossec/etc/shared/ar.conf <<ARCONF
# Wazuh active response shared configuration
# Recreated by CyberSOC recovery script.
ARCONF
  echo "Created /var/ossec/etc/shared/ar.conf"
else
  echo "/var/ossec/etc/shared/ar.conf already exists"
fi

# Some Wazuh installs also expect these shared placeholders.
touch /var/ossec/etc/shared/agent.conf 2>/dev/null || true
touch /var/ossec/etc/shared/merged.mg 2>/dev/null || true

chown -R root:wazuh /var/ossec/etc/shared 2>/dev/null || true
chmod 750 /var/ossec/etc/shared 2>/dev/null || true
chmod 640 /var/ossec/etc/shared/ar.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/shared/agent.conf 2>/dev/null || true
chmod 640 /var/ossec/etc/shared/merged.mg 2>/dev/null || true

echo "--- shared directory after repair ---"
ls -lah /var/ossec/etc/shared
'

echo
echo "=== 4. Validate ossec.conf XML ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
[ -n "$PY" ] || { echo "ERROR: python missing"; exit 1; }

"$PY" - <<PYCODE
import xml.etree.ElementTree as ET
p="/var/ossec/etc/ossec.conf"
root=ET.parse(p).getroot()
print("XML_ROOT=%s" % root.tag)
PYCODE
'

echo
echo "=== 5. Start Wazuh Manager services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
set +e

echo "--- status before ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- start ---"
/var/ossec/bin/wazuh-control start
RC=$?
echo "wazuh-control start rc=$RC"

sleep 40

echo
echo "--- status after ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- local listening ports ---"
(ss -lntup 2>/dev/null || netstat -lntup 2>/dev/null || true) | grep -E "55000|1514|1515|514|Proto" || true

echo
echo "--- recent important logs ---"
grep -Ei "error|invalid|fatal|critical|ossec.conf|ar.conf|wazuh-db|wazuh-apid|api" /var/ossec/logs/ossec.log 2>/dev/null | tail -160 || true

exit 0
' | tee "$BACKUP_DIR/manager-start-after-ar-conf.txt" || true

echo
echo "=== 6. Verify local Wazuh API inside manager ==="

API_LOCAL="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
[ -n "$PY" ] || { echo "PYTHON_MISSING"; exit 0; }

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
' || true
)"

echo "$API_LOCAL"

if ! echo "$API_LOCAL" | grep -Eq 'LOCAL_API_HTTP=(200|401)'; then
  echo
  echo "ERROR: Wazuh API still not reachable. Focused diagnostics:"
  docker exec "$MANAGER_CONTAINER" sh -lc '
    echo "--- wazuh status ---"
    /var/ossec/bin/wazuh-control status 2>/dev/null || true
    echo
    echo "--- ossec.log tail ---"
    tail -n 220 /var/ossec/logs/ossec.log 2>/dev/null || true
    echo
    echo "--- shared dir ---"
    ls -lah /var/ossec/etc/shared 2>/dev/null || true
  ' | tee "$BACKUP_DIR/failure-diagnostics.txt" || true
  cp "$LOG" "$LATEST"
  exit 1
fi

echo "PASS: Wazuh API is running locally."

echo
echo "=== 7. Verify Wazuh API from Docker network ==="

NET_TEST="$(
docker run --rm --network "$TARGET_NETWORK" wazuh/wazuh-manager:4.7.0 sh -lc '
PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
[ -n "$PY" ] || { echo "PYTHON_MISSING"; exit 0; }

"$PY" - <<PYCODE
import ssl, urllib.request
ctx=ssl._create_unverified_context()
for host in ["cybersoc-wazuh-manager-1"]:
    try:
        r=urllib.request.urlopen("https://%s:55000/" % host, context=ctx, timeout=8)
        print("%s HTTP %s" % (host, r.status))
    except Exception as e:
        msg=str(e)
        if "HTTP Error 401" in msg:
            print("%s HTTP 401" % host)
        else:
            print("%s ERROR %s" % (host, msg))
PYCODE
' 2>/dev/null || true
)"

echo "$NET_TEST"

if ! echo "$NET_TEST" | grep -Eq 'HTTP (200|401)'; then
  echo "ERROR: API is local but not reachable through Docker network."
  cp "$LOG" "$LATEST"
  exit 1
fi

echo "PASS: Wazuh API reachable through Docker network."

echo
echo "=== 8. Locate Wazuh API users file ==="

USERS_FILE="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
for f in \
  /var/ossec/api/configuration/security/users.yaml \
  /var/ossec/api/configuration/security/users.yml \
  /var/ossec/api/configuration/security/users.json
do
  [ -f "$f" ] && { echo "$f"; exit 0; }
done
find /var/ossec/api/configuration -type f 2>/dev/null | grep -Ei "users\.(yaml|yml|json)$" | head -n 1
'
)"

if [ -z "$USERS_FILE" ]; then
  echo "ERROR: Could not locate Wazuh API users file."
  docker exec "$MANAGER_CONTAINER" sh -lc 'find /var/ossec/api/configuration -maxdepth 5 -type f -print 2>/dev/null | sort'
  exit 1
fi

echo "Users file: $USERS_FILE"
docker cp "$MANAGER_CONTAINER:$USERS_FILE" "$BACKUP_DIR/users-file.before-reset"

echo
echo "=== 9. Reset Wazuh API user password ==="

docker exec \
  -e API_USER="$API_USER" \
  -e NEW_PASS="$NEW_PASS" \
  -e USERS_FILE="$USERS_FILE" \
  "$MANAGER_CONTAINER" sh -lc '
set -e

PY="/var/ossec/framework/python/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3 || command -v python || true)"
[ -n "$PY" ] || { echo "ERROR: python missing"; exit 1; }

"$PY" - <<PYCODE
from pathlib import Path
import os, re

try:
    import bcrypt
except Exception as e:
    raise SystemExit(f"ERROR: bcrypt not available: {e}")

api_user=os.environ["API_USER"]
new_pass=os.environ["NEW_PASS"]
users_file=Path(os.environ["USERS_FILE"])

s=users_file.read_text()
lines=s.splitlines()
new_hash=bcrypt.hashpw(new_pass.encode(), bcrypt.gensalt()).decode()
changed=False

for i,line in enumerate(lines):
    if re.search(r"username:\s*[\"'']?%s[\"'']?\s*$" % re.escape(api_user), line):
        base_indent=len(line)-len(line.lstrip())
        for j in range(i+1, min(i+80, len(lines))):
            stripped=lines[j].strip()
            indent=len(lines[j])-len(lines[j].lstrip())

            if j > i+1 and indent <= base_indent and "username:" in stripped:
                break

            if re.match(r"password\s*:", stripped):
                prefix=lines[j].split("password:",1)[0]
                lines[j]=f"{prefix}password: \"{new_hash}\""
                changed=True
                break

if not changed:
    raise SystemExit(f"ERROR: Could not find password field for user {api_user}")

users_file.write_text("\n".join(lines)+"\n")
print(f"Patched API password hash for {api_user}")
PYCODE
'

echo
echo "=== 10. Restart Wazuh services after password reset ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 40
/var/ossec/bin/wazuh-control status 2>/dev/null || true
' | tee "$BACKUP_DIR/status-after-password-reset.txt" || true

echo
echo "=== 11. Test reset API credential ==="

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
  echo "ERROR: Reset API credential did not authenticate. Restoring users file."
  docker cp "$BACKUP_DIR/users-file.before-reset" "$MANAGER_CONTAINER:$USERS_FILE"
  docker exec "$MANAGER_CONTAINER" sh -lc '/var/ossec/bin/wazuh-control restart' || true
  exit 1
fi

echo "PASS: Reset API credential works."

echo
echo "=== 12. Save credential locally on server only ==="

cat > "$SECRET_FILE" <<SECRET
Username: $API_USER
Password: $NEW_PASS
API URL for Dashboard: https://cybersoc-wazuh-manager-1:55000
SECRET

chmod 600 "$SECRET_FILE"

echo "Credential saved locally: $SECRET_FILE"
echo "Password not printed."

echo
echo "=== 13. Write Dashboard wazuh.yml ==="

mkdir -p "$(dirname "$WAZUH_CFG")"

[ -f "$WAZUH_CFG" ] && cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.before.bak"
[ -f "$OPENSEARCH_CFG" ] || { echo "ERROR: Missing $OPENSEARCH_CFG"; exit 1; }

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

sed -E 's/(password:[[:space:]]*).*/\1"****"/' "$WAZUH_CFG"

echo
echo "=== 14. Recreate Dashboard with corrected config ==="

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
echo "=== 15. Verify Dashboard config and API connectivity ==="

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
echo "=== 16. Dashboard route and important logs ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-after-ar-conf-fix.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 500 /tmp/wazuh-dashboard-after-ar-conf-fix.out || true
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
echo "Expected API status:"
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
