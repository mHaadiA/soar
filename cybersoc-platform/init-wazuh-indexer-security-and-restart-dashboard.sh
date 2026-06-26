#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-indexer-security-init-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-indexer-security-init-$TS.log"
LATEST="$OUT_DIR/wazuh-indexer-security-init-latest.log"
SUMMARY="$OUT_DIR/wazuh-indexer-security-init-latest-summary.txt"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

echo "============================================================"
echo "Initialize Wazuh Indexer Security and restart Dashboard"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Validate required containers ==="

if ! docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER"; then
  echo "ERROR: Wazuh Indexer is not running: $INDEXER_CONTAINER"
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh Manager is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 3. Confirm current Indexer condition ==="

curl -k -s -o /tmp/indexer-before.out \
  -w "Indexer before init HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-before.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-before.out 2>/dev/null; then
  echo "Confirmed: OpenSearch Security is not initialized."
else
  echo "Indexer did not return the exact security-not-initialized message."
  echo "Continuing anyway because dashboard is not ready."
fi

echo
echo "=== 4. Locate securityadmin tool, security config, and certificates inside Indexer ==="

docker exec -u 0 "$INDEXER_CONTAINER" bash -lc '
set -euo pipefail

echo "--- securityadmin.sh candidates ---"
find /usr/share/wazuh-indexer /usr/share/opensearch -name securityadmin.sh 2>/dev/null || true

echo
echo "--- security config candidates ---"
find /usr/share/wazuh-indexer /usr/share/opensearch -type f \( -name internal_users.yml -o -name roles.yml -o -name config.yml \) 2>/dev/null || true

echo
echo "--- certificate candidates ---"
find /usr/share/wazuh-indexer /usr/share/opensearch /etc -type f \( -name "root-ca.pem" -o -name "admin.pem" -o -name "admin-key.pem" -o -name "*admin*.pem" \) 2>/dev/null || true
'

echo
echo "=== 5. Run OpenSearch security initialization inside Indexer ==="

docker exec -u 0 "$INDEXER_CONTAINER" bash -lc '
set -euo pipefail

SECADMIN="$(find /usr/share/wazuh-indexer /usr/share/opensearch -name securityadmin.sh 2>/dev/null | head -n 1 || true)"

if [ -z "$SECADMIN" ]; then
  echo "ERROR: securityadmin.sh not found inside indexer."
  exit 1
fi

CONFIG_DIR=""

for d in \
  /usr/share/wazuh-indexer/opensearch-security \
  /usr/share/wazuh-indexer/plugins/opensearch-security/securityconfig \
  /usr/share/opensearch/plugins/opensearch-security/securityconfig
do
  if [ -d "$d" ] && [ -f "$d/internal_users.yml" ]; then
    CONFIG_DIR="$d"
    break
  fi
done

if [ -z "$CONFIG_DIR" ]; then
  CONFIG_DIR="$(dirname "$(find /usr/share/wazuh-indexer /usr/share/opensearch -name internal_users.yml 2>/dev/null | head -n 1)")"
fi

if [ -z "$CONFIG_DIR" ] || [ ! -f "$CONFIG_DIR/internal_users.yml" ]; then
  echo "ERROR: OpenSearch security config directory not found."
  exit 1
fi

ROOT_CA="$(find /usr/share/wazuh-indexer /usr/share/opensearch /etc -type f -name root-ca.pem 2>/dev/null | head -n 1 || true)"
ADMIN_CERT="$(find /usr/share/wazuh-indexer /usr/share/opensearch /etc -type f -name admin.pem 2>/dev/null | head -n 1 || true)"
ADMIN_KEY="$(find /usr/share/wazuh-indexer /usr/share/opensearch /etc -type f -name admin-key.pem 2>/dev/null | head -n 1 || true)"

if [ -z "$ROOT_CA" ] || [ -z "$ADMIN_CERT" ] || [ -z "$ADMIN_KEY" ]; then
  echo "ERROR: Required admin/root certificates not found."
  echo "ROOT_CA=$ROOT_CA"
  echo "ADMIN_CERT=$ADMIN_CERT"
  echo "ADMIN_KEY=$ADMIN_KEY"
  exit 1
fi

echo "Using securityadmin: $SECADMIN"
echo "Using config dir:    $CONFIG_DIR"
echo "Using root CA:       $ROOT_CA"
echo "Using admin cert:    $ADMIN_CERT"
echo "Using admin key:     $ADMIN_KEY"

bash "$SECADMIN" \
  -cd "$CONFIG_DIR" \
  -icl \
  -nhnv \
  -cacert "$ROOT_CA" \
  -cert "$ADMIN_CERT" \
  -key "$ADMIN_KEY" \
  -h 127.0.0.1 \
  -p 9200

echo "Security initialization command completed."
'

echo
echo "=== 6. Wait and verify Indexer after security initialization ==="

sleep 15

curl -k -s -o /tmp/indexer-after-noauth.out \
  -w "Indexer after init no-auth HTTP %{http_code}\n" \
  https://127.0.0.1:9200/ || true

cat /tmp/indexer-after-noauth.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/indexer-after-noauth.out 2>/dev/null; then
  echo "ERROR: Indexer still says OpenSearch Security not initialized."
  echo "Review log: $LOG"
  exit 1
fi

echo
echo "=== 7. Try common Indexer credentials after initialization ==="

CANDIDATES_FILE="/tmp/wazuh-indexer-candidates-after-init.txt"
: > "$CANDIDATES_FILE"

add_candidate() {
  local user="$1"
  local pass="$2"
  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES_FILE"
  fi
}

add_candidate "${INDEXER_USERNAME:-}" "${INDEXER_PASSWORD:-}"
add_candidate "${WAZUH_INDEXER_USERNAME:-}" "${WAZUH_INDEXER_PASSWORD:-}"
add_candidate "admin" "SecretPassword"
add_candidate "admin" "admin"
add_candidate "kibanaserver" "kibanaserver"

for f in .env .env.production backend/.env wazuh.env docker-compose*.yml wazuh*.yml; do
  [ -f "$f" ] || continue
  grep -E "INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD|DASHBOARD_PASSWORD" "$f" 2>/dev/null \
    | sed -E 's/^[[:space:]-]*//; s/export //; s/[[:space:]]+#.*$//' \
    | while IFS= read -r line; do
        val="$(echo "$line" | sed -E 's/.*[:=][[:space:]]*//; s/^["'\'']//; s/["'\'']$//')"
        [ -n "$val" ] || continue
        add_candidate "admin" "$val"
        add_candidate "kibanaserver" "$val"
      done || true
done

sort -u "$CANDIDATES_FILE" -o "$CANDIDATES_FILE"

INDEXER_USERNAME_OK=""
INDEXER_PASSWORD_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(curl -k -s -u "$user:$pass" -o /tmp/indexer-auth-after.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"

  echo "Tried Indexer user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    INDEXER_USERNAME_OK="$user"
    INDEXER_PASSWORD_OK="$pass"
    break
  fi
done < "$CANDIDATES_FILE"

if [ -z "$INDEXER_USERNAME_OK" ]; then
  echo
  echo "WARNING: Security appears initialized, but no tested credential returned HTTP 200."
  echo "Dashboard may still fail until correct Indexer credentials are supplied."
  echo
  echo "Rerun with:"
  echo "INDEXER_USERNAME='admin' INDEXER_PASSWORD='REAL_PASSWORD' ./init-wazuh-indexer-security-and-restart-dashboard.sh"
  echo
  echo "Last Indexer auth response:"
  head -c 500 /tmp/indexer-auth-after.out || true
  echo
else
  echo "Valid Indexer user found: $INDEXER_USERNAME_OK"
  echo "Password not printed."
fi

echo
echo "=== 8. Determine Docker networks ==="

INDEXER_NETWORK="$(docker inspect "$INDEXER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"
MANAGER_NETWORK="$(docker inspect "$MANAGER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | head -n 1)"

INDEXER_IP="$(docker inspect "$INDEXER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"
MANAGER_IP="$(docker inspect "$MANAGER_CONTAINER" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')"

echo "Indexer network: $INDEXER_NETWORK"
echo "Manager network: $MANAGER_NETWORK"
echo "Indexer IP:      $INDEXER_IP"
echo "Manager IP:      $MANAGER_IP"

echo
echo "=== 9. Recreate dashboard config if Indexer credentials were found ==="

mkdir -p wazuh-dashboard-config/wazuh

if [ -n "$INDEXER_USERNAME_OK" ]; then
  if [ -f wazuh-dashboard-config/opensearch_dashboards.yml ]; then
    cp wazuh-dashboard-config/opensearch_dashboards.yml "$BACKUP_DIR/opensearch_dashboards.yml.bak"
  fi

  if [ -f wazuh-dashboard-config/wazuh/wazuh.yml ]; then
    cp wazuh-dashboard-config/wazuh/wazuh.yml "$BACKUP_DIR/wazuh.yml.bak"
  fi

  API_USERNAME_OK="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
  API_PASSWORD_OK="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

  cat > wazuh-dashboard-config/opensearch_dashboards.yml <<YAML
server.host: "0.0.0.0"
server.port: 5601
server.ssl.enabled: false

opensearch.hosts: ["https://$INDEXER_IP:9200"]
opensearch.username: "$INDEXER_USERNAME_OK"
opensearch.password: "$INDEXER_PASSWORD_OK"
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
      username: "$API_USERNAME_OK"
      password: "$API_PASSWORD_OK"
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

  echo "Dashboard configs refreshed."
else
  echo "Skipping dashboard config rewrite because Indexer credential was not confirmed."
fi

echo
echo "=== 10. Restart Wazuh Dashboard ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

if [ -n "$INDEXER_USERNAME_OK" ]; then
  docker run -d \
    --name "$DASHBOARD_CONTAINER" \
    --network "$INDEXER_NETWORK" \
    --restart unless-stopped \
    -p 0.0.0.0:5601:5601 \
    -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
    -v "$PWD/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
    wazuh/wazuh-dashboard:4.7.0
else
  docker run -d \
    --name "$DASHBOARD_CONTAINER" \
    --network "$INDEXER_NETWORK" \
    --restart unless-stopped \
    -p 0.0.0.0:5601:5601 \
    wazuh/wazuh-dashboard:4.7.0
fi

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  echo "Connecting dashboard to manager network: $MANAGER_NETWORK"
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
fi

echo "Waiting for dashboard startup..."
sleep 45

echo
echo "=== 11. Check Dashboard readiness ==="

READY="no"
LAST_CODE=""

for i in $(seq 1 36); do
  LAST_CODE="$(curl -s -o /tmp/wazuh-dashboard-page.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
  echo "Attempt $i/36: HTTP $LAST_CODE"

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
echo "=== 12. Dashboard page preview ==="
head -c 1000 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 13. Important Dashboard log lines ==="
docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|security_exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|opensearch|indexer|wazuh api|plugin" || true

echo
echo "=== 14. Full Dashboard log tail ==="
docker logs --tail 120 "$DASHBOARD_CONTAINER" || true

cat > "$SUMMARY" <<SUMMARY
Wazuh Indexer Security Initialization Summary

Ready:
$READY

Last dashboard HTTP code:
$LAST_CODE

Dashboard URL:
http://10.50.35.186:5601/

Indexer container:
$INDEXER_CONTAINER

Manager container:
$MANAGER_CONTAINER

Dashboard container:
$DASHBOARD_CONTAINER

Indexer security status:
Previous error was "OpenSearch Security not initialized".
This script attempted to initialize OpenSearch Security using securityadmin.sh.

Confirmed Indexer credential user:
${INDEXER_USERNAME_OK:-not confirmed}

Secrets:
Not printed.

Backup directory:
$BACKUP_DIR

If still not ready:
Review section 13 in:
$LATEST
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$READY" = "yes" ]; then
  echo "SUCCESS: Wazuh Dashboard appears ready."
  echo "Open: http://10.50.35.186:5601/"
else
  echo "NOT READY: Dashboard still not ready."
  echo "Paste section 13 important log lines for the exact next fix."
fi
echo
echo "Summary: $SUMMARY"
echo "Log: $LATEST"
echo "============================================================"
