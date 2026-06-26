#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/rerun-wazuh-securityadmin-with-java-$TS.log"
LATEST="$OUT_DIR/rerun-wazuh-securityadmin-with-java-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

echo "============================================================"
echo "Rerun Wazuh Indexer securityadmin with Java configured"
echo "============================================================"

echo
echo "=== 1. Current Indexer status ==="

curl -k -s -o /tmp/indexer-before-securityadmin.out \
  -w "Indexer before securityadmin HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-before-securityadmin.out || true
echo

echo
echo "=== 2. Run securityadmin.sh inside Indexer with OPENSEARCH_JAVA_HOME ==="

docker exec -u 0 "$INDEXER_CONTAINER" bash -lc '
set -euo pipefail

echo "--- Locate Java ---"

for j in \
  /usr/share/wazuh-indexer/jdk \
  /usr/share/opensearch/jdk \
  /usr/lib/jvm/java-11-openjdk-amd64 \
  /usr/lib/jvm/java-17-openjdk-amd64
do
  if [ -x "$j/bin/java" ]; then
    export OPENSEARCH_JAVA_HOME="$j"
    export JAVA_HOME="$j"
    break
  fi
done

if [ -z "${JAVA_HOME:-}" ]; then
  echo "ERROR: Java not found inside indexer container."
  find / -path "*/bin/java" 2>/dev/null | head -20 || true
  exit 1
fi

echo "JAVA_HOME=$JAVA_HOME"
"$JAVA_HOME/bin/java" -version || true

echo
echo "--- Locate securityadmin/config/certs ---"

SECADMIN="$(find /usr/share/wazuh-indexer /usr/share/opensearch -name securityadmin.sh 2>/dev/null | head -n 1)"
CONFIG_DIR="/usr/share/wazuh-indexer/opensearch-security"
ROOT_CA="/usr/share/wazuh-indexer/certs/root-ca.pem"
ADMIN_CERT="/usr/share/wazuh-indexer/certs/admin.pem"
ADMIN_KEY="/usr/share/wazuh-indexer/certs/admin-key.pem"

echo "SECADMIN=$SECADMIN"
echo "CONFIG_DIR=$CONFIG_DIR"
echo "ROOT_CA=$ROOT_CA"
echo "ADMIN_CERT=$ADMIN_CERT"
echo "ADMIN_KEY=$ADMIN_KEY"

for f in "$SECADMIN" "$CONFIG_DIR/internal_users.yml" "$ROOT_CA" "$ADMIN_CERT" "$ADMIN_KEY"; do
  if [ ! -e "$f" ]; then
    echo "ERROR: Missing required file: $f"
    exit 1
  fi
done

echo
echo "--- Show security config files ---"
ls -lah "$CONFIG_DIR"
echo

echo "--- Run securityadmin ---"

bash "$SECADMIN" \
  -cd "$CONFIG_DIR" \
  -icl \
  -nhnv \
  -cacert "$ROOT_CA" \
  -cert "$ADMIN_CERT" \
  -key "$ADMIN_KEY" \
  -h 127.0.0.1 \
  -p 9200

echo
echo "securityadmin.sh completed."
'

echo
echo "=== 3. Wait and verify Indexer after securityadmin ==="

sleep 15

curl -k -s -o /tmp/indexer-after-securityadmin.out \
  -w "Indexer after securityadmin no-auth HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-after-securityadmin.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-after-securityadmin.out; then
  echo "ERROR: Security is still not initialized."
  echo "Review log: $LOG"
  exit 1
fi

echo
echo "=== 4. Test common Indexer credentials ==="

CANDIDATES="/tmp/wazuh-indexer-auth-candidates-after-securityadmin.txt"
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
        add_candidate "admin" "$val"
        add_candidate "kibanaserver" "$val"
      done || true
done

sort -u "$CANDIDATES" -o "$CANDIDATES"

INDEXER_USER_OK=""
INDEXER_PASS_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(curl -k -s -u "$user:$pass" -o /tmp/indexer-auth-test.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"
  echo "Tried Indexer user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    INDEXER_USER_OK="$user"
    INDEXER_PASS_OK="$pass"
    break
  fi
done < "$CANDIDATES"

if [ -z "$INDEXER_USER_OK" ]; then
  echo
  echo "Security is initialized, but none of the tested credentials worked."
  echo "Now run this to inspect available internal users:"
  echo "docker exec -u 0 $INDEXER_CONTAINER sh -lc 'grep -n \"^[a-zA-Z0-9_-].*:\" /usr/share/wazuh-indexer/opensearch-security/internal_users.yml'"
  echo
  echo "Then provide the correct password or reset the dashboard user."
  exit 1
fi

echo "Valid Indexer user found: $INDEXER_USER_OK"
echo "Password not printed."

echo
echo "=== 5. Refresh dashboard config using valid Indexer credentials ==="

INDEXER_IP="$(docker inspect "$INDEXER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"
MANAGER_IP="$(docker inspect cybersoc-wazuh-manager-1 --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"
INDEXER_NETWORK="$(docker inspect "$INDEXER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"
MANAGER_NETWORK="$(docker inspect cybersoc-wazuh-manager-1 --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"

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
echo "=== 6. Recreate Wazuh Dashboard container ==="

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

echo "Waiting for Dashboard..."
sleep 45

echo
echo "=== 7. Dashboard readiness ==="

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
echo "=== 8. Page preview ==="
head -c 1000 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 9. Important dashboard logs ==="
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
  echo "Paste the Important dashboard logs section above."
fi
echo "Log: $LATEST"
echo "============================================================"
