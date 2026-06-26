#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-admin-dn-mounted-file-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-admin-dn-mounted-file-$TS.log"
LATEST="$OUT_DIR/wazuh-admin-dn-mounted-file-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

ADMIN_DN='CN=admin,OU=Wazuh,O=Wazuh,L=California,C=US'

echo "============================================================"
echo "Fix Wazuh admin_dn for mounted opensearch.yml"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Current indexer response ==="
curl -k -s -o /tmp/indexer-before-admin-dn-mounted.out \
  -w "Indexer before admin_dn fix HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-before-admin-dn-mounted.out || true
echo

echo
echo "=== 3. Locate opensearch.yml inside indexer ==="

INDEXER_CONFIG_PATH="$(
  docker exec -u 0 "$INDEXER_CONTAINER" sh -lc '
    for f in \
      /usr/share/wazuh-indexer/opensearch.yml \
      /usr/share/wazuh-indexer/config/opensearch.yml \
      /usr/share/opensearch/config/opensearch.yml
    do
      if [ -f "$f" ]; then
        echo "$f"
        exit 0
      fi
    done

    find /usr/share/wazuh-indexer /usr/share/opensearch -name opensearch.yml 2>/dev/null | head -n 1
  '
)"

if [ -z "$INDEXER_CONFIG_PATH" ]; then
  echo "ERROR: Could not find opensearch.yml inside indexer."
  exit 1
fi

echo "Indexer config path inside container: $INDEXER_CONFIG_PATH"

docker cp "$INDEXER_CONTAINER:$INDEXER_CONFIG_PATH" "$BACKUP_DIR/opensearch.yml.before-admin-dn.bak"

echo
echo "=== 4. Inspect Docker mounts ==="

docker inspect "$INDEXER_CONTAINER" \
  --format '{{range .Mounts}}{{println .Source "|" .Destination "|" .RW}}{{end}}' \
  | tee "$BACKUP_DIR/indexer-mounts.txt"

HOST_CONFIG_PATH="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range .Mounts}}{{println .Source "|" .Destination "|" .RW}}{{end}}' \
  | awk -F'|' -v dest="$INDEXER_CONFIG_PATH" '$2 == dest {print $1; exit}'
)"

if [ -n "$HOST_CONFIG_PATH" ] && [ -f "$HOST_CONFIG_PATH" ]; then
  echo
  echo "=== 5A. opensearch.yml is bind-mounted. Patch host file ==="
  echo "Host config path: $HOST_CONFIG_PATH"

  cp "$HOST_CONFIG_PATH" "$BACKUP_DIR/opensearch.yml.host.bak"

  TMP_HOST="$HOST_CONFIG_PATH.tmp-admin-dn"

  awk '
  BEGIN { skip=0 }
  /^plugins\.security\.authcz\.admin_dn:/ { skip=1; next }
  skip==1 && /^[[:space:]]*-/ { next }
  skip==1 && /^[[:space:]]+/ { next }
  { skip=0; print }
  ' "$HOST_CONFIG_PATH" > "$TMP_HOST"

  {
    echo ""
    echo "plugins.security.authcz.admin_dn:"
    echo "  - \"'"$ADMIN_DN"'\""
  } >> "$TMP_HOST"

  cat "$TMP_HOST" > "$HOST_CONFIG_PATH"
  rm -f "$TMP_HOST"

  echo "Patched host-mounted config:"
  grep -n -A4 -B2 "plugins.security.authcz.admin_dn" "$HOST_CONFIG_PATH" || true

else
  echo
  echo "=== 5B. No direct host mount found. Patch inside container without mv ==="

  docker exec -u 0 \
    -e ADMIN_DN="$ADMIN_DN" \
    -e INDEXER_CONFIG_PATH="$INDEXER_CONFIG_PATH" \
    "$INDEXER_CONTAINER" sh -lc '
set -eu

CFG="$INDEXER_CONFIG_PATH"
TMP="/tmp/opensearch.yml.tmp-admin-dn"

cp "$CFG" /tmp/opensearch.yml.before-admin-dn.bak

awk "
BEGIN { skip=0 }
\$0 ~ /^plugins\\.security\\.authcz\\.admin_dn:/ { skip=1; next }
skip==1 && \$0 ~ /^[[:space:]]*-/ { next }
skip==1 && \$0 ~ /^[[:space:]]+/ { next }
{ skip=0; print }
" "$CFG" > "$TMP"

{
  echo ""
  echo "plugins.security.authcz.admin_dn:"
  echo "  - \"${ADMIN_DN}\""
} >> "$TMP"

# Do not mv over mounted/config file. Overwrite contents instead.
cat "$TMP" > "$CFG"
rm -f "$TMP"

echo "Patched container config:"
grep -n -A4 -B2 "plugins.security.authcz.admin_dn" "$CFG" || true
'
fi

echo
echo "=== 6. Restart Wazuh Indexer to load admin_dn ==="

docker restart "$INDEXER_CONTAINER"

echo "Waiting for indexer restart..."
sleep 70

echo
echo "=== 7. Verify indexer response after restart ==="

for i in $(seq 1 30); do
  CODE="$(curl -k -s -o /tmp/indexer-after-admin-dn-restart.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"
  echo "Attempt $i/30: HTTP $CODE"
  cat /tmp/indexer-after-admin-dn-restart.out || true
  echo

  if [ "$CODE" = "503" ] || [ "$CODE" = "401" ] || [ "$CODE" = "200" ]; then
    break
  fi

  sleep 10
done

echo
echo "=== 8. Run securityadmin.sh ==="

docker exec -u 0 "$INDEXER_CONTAINER" sh -lc '
set -eu

export OPENSEARCH_JAVA_HOME="/usr/share/wazuh-indexer/jdk"
export JAVA_HOME="/usr/share/wazuh-indexer/jdk"

SECADMIN="/usr/share/wazuh-indexer/plugins/opensearch-security/tools/securityadmin.sh"
CONFIG_DIR="/usr/share/wazuh-indexer/opensearch-security"
ROOT_CA="/usr/share/wazuh-indexer/certs/root-ca.pem"
ADMIN_CERT="/usr/share/wazuh-indexer/certs/admin.pem"
ADMIN_KEY="/usr/share/wazuh-indexer/certs/admin-key.pem"

echo "--- Java ---"
"$JAVA_HOME/bin/java" -version || true

echo
echo "--- Admin certificate subject ---"
openssl x509 -in "$ADMIN_CERT" -noout -subject || true

echo
echo "--- opensearch.yml admin_dn ---"
grep -n -A4 -B2 "plugins.security.authcz.admin_dn" /usr/share/wazuh-indexer/opensearch.yml || true

echo
echo "--- Run securityadmin ---"
sh "$SECADMIN" \
  -cd "$CONFIG_DIR" \
  -icl \
  -nhnv \
  -cacert "$ROOT_CA" \
  -cert "$ADMIN_CERT" \
  -key "$ADMIN_KEY" \
  -h 127.0.0.1 \
  -p 9200

echo
echo "securityadmin.sh completed successfully."
'

echo
echo "=== 9. Verify indexer no longer says OpenSearch Security not initialized ==="

sleep 20

curl -k -s -o /tmp/indexer-after-securityadmin-mounted.out \
  -w "Indexer after securityadmin no-auth HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-after-securityadmin-mounted.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-after-securityadmin-mounted.out; then
  echo "ERROR: Indexer still says OpenSearch Security not initialized."
  cp "$LOG" "$LATEST"
  exit 1
fi

echo
echo "=== 10. Discover working Indexer credentials ==="

CANDIDATES="/tmp/indexer-candidates-mounted-fix.txt"
: > "$CANDIDATES"

add_candidate() {
  local user="$1"
  local pass="$2"
  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES"
  fi
}

add_candidate "${INDEXER_USERNAME:-}" "${INDEXER_PASSWORD:-}"
add_candidate "${WAZUH_INDEXER_USERNAME:-}" "${WAZUH_INDEXER_PASSWORD:-}"
add_candidate "admin" "SecretPassword"
add_candidate "admin" "admin"
add_candidate "kibanaserver" "kibanaserver"

for f in .env .env.production backend/.env wazuh.env docker-compose*.yml wazuh*.yml; do
  [ -f "$f" ] || continue
  grep -E "INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD|DASHBOARD_PASSWORD|ADMIN_PASSWORD" "$f" 2>/dev/null \
    | sed -E 's/^[[:space:]-]*//; s/export //; s/[[:space:]]+#.*$//' \
    | while IFS= read -r line; do
        val="$(echo "$line" | sed -E 's/.*[:=][[:space:]]*//; s/^["'\'']//; s/["'\'']$//')"
        [ -n "$val" ] || continue
        printf "admin:%s\n" "$val" >> "$CANDIDATES"
        printf "kibanaserver:%s\n" "$val" >> "$CANDIDATES"
      done || true
done

sort -u "$CANDIDATES" -o "$CANDIDATES"

INDEXER_USER_OK=""
INDEXER_PASS_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(curl -k -s -u "$user:$pass" -o /tmp/indexer-auth-mounted.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"
  echo "Tried Indexer user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    INDEXER_USER_OK="$user"
    INDEXER_PASS_OK="$pass"
    break
  fi
done < "$CANDIDATES"

if [ -z "$INDEXER_USER_OK" ]; then
  echo
  echo "Security is initialized, but no tested credential worked."
  echo "Inspect users:"
  echo "docker exec -u 0 $INDEXER_CONTAINER sh -lc 'grep -n \"^[a-zA-Z0-9_-].*:\" /usr/share/wazuh-indexer/opensearch-security/internal_users.yml'"
  cp "$LOG" "$LATEST"
  exit 1
fi

echo "Working Indexer user: $INDEXER_USER_OK"
echo "Password not printed."

echo
echo "=== 11. Refresh Wazuh Dashboard config ==="

INDEXER_IP="$(docker inspect "$INDEXER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"
MANAGER_IP="$(docker inspect "$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"

INDEXER_NETWORK="$(docker inspect "$INDEXER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"
MANAGER_NETWORK="$(docker inspect "$MANAGER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"

API_USER="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
API_PASS="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

mkdir -p wazuh-dashboard-config/wazuh

cat > wazuh-dashboard-config/opensearch_dashboards.yml <<YAML
server.host: "0.0.0.0"
server.port: 5601
server.ssl.enabled: false

opensearch.hosts: ["https://$INDEXER_IP:9200"]
opensearch.username: "$INDEXER_USER_OK"
opensearch.password: "$INDEXER_PASS_OK"
opensearch.ssl.verificationMode: none
opensearch.requestHeadersWhitelist: ["securitytenant","Authorization"]

opensearch_security.multitenancy.enabled: false
opensearch_security.readonly_mode.roles: ["kibana_read_only"]

uiSettings.overrides.defaultRoute: /app/wazuh
YAML

cat > wazuh-dashboard-config/wazuh/wazuh.yml <<YAML
hosts:
  - default:
      url: https://$MANAGER_IP
      port: 55000
      username: "$API_USER"
      password: "$API_PASS"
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

echo "Dashboard config refreshed."

echo
echo "=== 12. Recreate Wazuh Dashboard ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$INDEXER_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  wazuh/wazuh-dashboard:4.7.0

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
fi

echo "Waiting for dashboard startup..."
sleep 60

echo
echo "=== 13. Dashboard readiness ==="

READY="no"

for i in $(seq 1 36); do
  code="$(curl -s -o /tmp/wazuh-dashboard-page.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
  echo "Attempt $i/36: HTTP $code"

  if grep -qi "Wazuh dashboard server is not ready yet" /tmp/wazuh-dashboard-page.out 2>/dev/null; then
    echo "Still not ready..."
  else
    if grep -Eiq "Wazuh|OpenSearch Dashboards|login|Loading" /tmp/wazuh-dashboard-page.out 2>/dev/null; then
      READY="yes"
      break
    fi
  fi

  sleep 10
done

echo
echo "=== 14. Dashboard page preview ==="
head -c 1200 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 15. Important dashboard logs ==="
docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|security_exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|opensearch|indexer|wazuh api|plugin" || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$READY" = "yes" ]; then
  echo "SUCCESS: Wazuh Dashboard appears ready."
  echo "Open: http://10.50.35.186:5601/"
else
  echo "NOT READY: Dashboard still not ready."
  echo "Paste section 15 important dashboard logs."
fi
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
