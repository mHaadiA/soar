#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/force-init-wazuh-indexer-security-$TS.log"
LATEST="$OUT_DIR/force-init-wazuh-indexer-security-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

echo "============================================================"
echo "Force initialize Wazuh Indexer Security"
echo "============================================================"

echo
echo "=== 1. Current status ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify current indexer response ==="
curl -k -s -o /tmp/indexer-before.out \
  -w "Indexer HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true
cat /tmp/indexer-before.out || true
echo

echo
echo "=== 3. Run security initialization inside indexer ==="

docker exec -u 0 "$INDEXER_CONTAINER" bash -lc '
set +e

export OPENSEARCH_JAVA_HOME="/usr/share/wazuh-indexer/jdk"
export JAVA_HOME="/usr/share/wazuh-indexer/jdk"

SECADMIN="/usr/share/wazuh-indexer/plugins/opensearch-security/tools/securityadmin.sh"
CONFIG_DIR="/usr/share/wazuh-indexer/opensearch-security"
ROOT_CA="/usr/share/wazuh-indexer/certs/root-ca.pem"
ADMIN_CERT="/usr/share/wazuh-indexer/certs/admin.pem"
ADMIN_KEY="/usr/share/wazuh-indexer/certs/admin-key.pem"

echo "--- Java ---"
ls -lah "$JAVA_HOME/bin/java" || exit 1
"$JAVA_HOME/bin/java" -version || true

echo
echo "--- Required files ---"
for f in "$SECADMIN" "$CONFIG_DIR/config.yml" "$CONFIG_DIR/internal_users.yml" "$CONFIG_DIR/roles.yml" "$ROOT_CA" "$ADMIN_CERT" "$ADMIN_KEY"; do
  echo "$f"
  if [ ! -e "$f" ]; then
    echo "MISSING: $f"
    exit 1
  fi
done

echo
echo "--- Security config directory ---"
ls -lah "$CONFIG_DIR"

echo
echo "--- Try Wazuh native indexer-security-init.sh if present ---"
if [ -x /usr/share/wazuh-indexer/bin/indexer-security-init.sh ]; then
  /usr/share/wazuh-indexer/bin/indexer-security-init.sh
  RC=$?
  echo "indexer-security-init.sh exit code: $RC"
else
  echo "indexer-security-init.sh not found or not executable"
  RC=99
fi

echo
echo "--- Run securityadmin.sh directly ---"
bash "$SECADMIN" \
  -cd "$CONFIG_DIR" \
  -icl \
  -nhnv \
  -cacert "$ROOT_CA" \
  -cert "$ADMIN_CERT" \
  -key "$ADMIN_KEY" \
  -h 127.0.0.1 \
  -p 9200

RC2=$?
echo "securityadmin.sh exit code: $RC2"

exit $RC2
'

echo
echo "=== 4. Wait and verify indexer no longer says security not initialized ==="
sleep 20

curl -k -s -o /tmp/indexer-after.out \
  -w "Indexer after init HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-after.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-after.out; then
  echo "ERROR: Indexer still says OpenSearch Security not initialized."
  echo "Review log: $LOG"
  cp "$LOG" "$LATEST"
  exit 1
fi

echo
echo "=== 5. Test common credentials ==="

CANDIDATES="/tmp/indexer-candidates-after-init.txt"
cat > "$CANDIDATES" <<'CRED'
admin:SecretPassword
admin:admin
kibanaserver:kibanaserver
CRED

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

  code="$(curl -k -s -u "$user:$pass" -o /tmp/indexer-auth.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"
  echo "Tried Indexer user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    INDEXER_USER_OK="$user"
    INDEXER_PASS_OK="$pass"
    break
  fi
done < "$CANDIDATES"

if [ -z "$INDEXER_USER_OK" ]; then
  echo
  echo "Security is initialized, but tested credentials did not work."
  echo "Run this to inspect internal users:"
  echo "docker exec -u 0 $INDEXER_CONTAINER sh -lc 'grep -n \"^[a-zA-Z0-9_-].*:\" /usr/share/wazuh-indexer/opensearch-security/internal_users.yml'"
  echo
  cp "$LOG" "$LATEST"
  exit 1
fi

echo "Valid Indexer user found: $INDEXER_USER_OK"
echo "Password not printed."

echo
echo "=== 6. Refresh dashboard config ==="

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

echo "Dashboard config written."

echo
echo "=== 7. Recreate Wazuh Dashboard ==="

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
echo "=== 8. Dashboard readiness check ==="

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
echo "=== 9. Page preview ==="
head -c 1200 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 10. Important dashboard logs ==="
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
  echo "Paste section 10 important dashboard logs."
fi
echo "Log: $LATEST"
echo "============================================================"
