#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-api-offline-fix-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/wazuh-api-offline-fix-$TS.log"
LATEST="$OUT_DIR/wazuh-api-offline-fix-latest.log"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"

DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"
DASHBOARD_OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
DASHBOARD_WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

WAZUH_API_HOST="$MANAGER_CONTAINER"
WAZUH_API_PORT="55000"

echo "============================================================"
echo "Fix Wazuh Dashboard API Offline"
echo "============================================================"

echo
echo "=== 1. Current Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Verify manager API from host ==="

HOST_API_CODE="$(curl -k -s -o /tmp/wazuh-api-host.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Host -> Wazuh Manager API HTTP $HOST_API_CODE"
cat /tmp/wazuh-api-host.out || true
echo

if [ "$HOST_API_CODE" != "401" ] && [ "$HOST_API_CODE" != "200" ]; then
  echo "ERROR: Wazuh Manager API is not reachable from host on https://127.0.0.1:55000"
  echo "Check manager logs:"
  echo "docker logs --tail 200 $MANAGER_CONTAINER"
  exit 1
fi

echo "Manager API is reachable from host."

echo
echo "=== 3. Detect Docker networks ==="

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

if [ -z "$INDEXER_NETWORK" ] || [ -z "$MANAGER_NETWORK" ]; then
  echo "ERROR: Could not detect indexer/manager Docker networks."
  exit 1
fi

echo "Indexer network: $INDEXER_NETWORK"
echo "Manager network: $MANAGER_NETWORK"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format "{{with index .NetworkSettings.Networks \"$MANAGER_NETWORK\"}}{{.IPAddress}}{{end}}"
)"

if [ -n "$MANAGER_IP" ]; then
  WAZUH_API_HOST="$MANAGER_IP"
fi

echo "Manager API host for dashboard: $WAZUH_API_HOST"

echo
echo "=== 4. Backup current dashboard configs ==="

mkdir -p "$(dirname "$DASHBOARD_WAZUH_CFG")"

if [ -f "$DASHBOARD_OPENSEARCH_CFG" ]; then
  cp "$DASHBOARD_OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"
else
  echo "ERROR: Missing $DASHBOARD_OPENSEARCH_CFG"
  echo "This file is required because Wazuh Dashboard is already working with the Indexer."
  exit 1
fi

if [ -f "$DASHBOARD_WAZUH_CFG" ]; then
  cp "$DASHBOARD_WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.bak"
fi

echo
echo "=== 5. Detect current Wazuh API credentials without printing secrets ==="

API_USER="${API_USERNAME:-${WAZUH_API_USERNAME:-}}"
API_PASS="${API_PASSWORD:-${WAZUH_API_PASSWORD:-}}"

if [ -z "$API_USER" ] && [ -f "$DASHBOARD_WAZUH_CFG" ]; then
  API_USER="$(awk '/username:/ {print $2; exit}' "$DASHBOARD_WAZUH_CFG" | sed -E 's/^["'\'']?|["'\'']?$//g' || true)"
fi

if [ -z "$API_PASS" ] && [ -f "$DASHBOARD_WAZUH_CFG" ]; then
  API_PASS="$(awk '/password:/ {print $2; exit}' "$DASHBOARD_WAZUH_CFG" | sed -E 's/^["'\'']?|["'\'']?$//g' || true)"
fi

CANDIDATES="/tmp/wazuh-api-credential-candidates.txt"
: > "$CANDIDATES"

add_candidate() {
  local user="$1"
  local pass="$2"
  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES"
  fi
}

add_candidate "$API_USER" "$API_PASS"
add_candidate "wazuh-wui" "MyS3cr37P450r.*-"
add_candidate "wazuh-wui" "wazuh-wui"
add_candidate "wazuh" "wazuh"

for f in .env .env.production backend/.env wazuh.env docker-compose*.yml wazuh*.yml "$DASHBOARD_WAZUH_CFG"; do
  [ -f "$f" ] || continue
  grep -E "API_USERNAME|API_PASSWORD|WAZUH_API_USERNAME|WAZUH_API_PASSWORD|username:|password:" "$f" 2>/dev/null \
    | sed -E 's/^[[:space:]-]*//; s/export //; s/[[:space:]]+#.*$//' \
    | while IFS= read -r line; do
        case "$line" in
          *USERNAME*|username:*)
            u="$(echo "$line" | sed -E 's/.*[:=][[:space:]]*//; s/^["'\'']//; s/["'\'']$//')"
            ;;
          *PASSWORD*|password:*)
            p="$(echo "$line" | sed -E 's/.*[:=][[:space:]]*//; s/^["'\'']//; s/["'\'']$//')"
            [ -n "${u:-}" ] && [ -n "$p" ] && add_candidate "$u" "$p"
            ;;
        esac
      done || true
done

sort -u "$CANDIDATES" -o "$CANDIDATES"

echo "Credential candidates prepared. Secrets are not printed."

echo
echo "=== 6. Test Wazuh API authentication from host ==="

API_USER_OK=""
API_PASS_OK=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(curl -k -s -u "$user:$pass" -o /tmp/wazuh-api-auth.out -w "%{http_code}" https://127.0.0.1:55000/security/user/authenticate || true)"
  echo "Tried Wazuh API user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    API_USER_OK="$user"
    API_PASS_OK="$pass"
    break
  fi
done < "$CANDIDATES"

if [ -z "$API_USER_OK" ]; then
  echo
  echo "WARNING: Could not authenticate to Wazuh API with detected candidates."
  echo "The API is reachable, but credentials are not confirmed."
  echo
  echo "You can rerun with the correct credentials:"
  echo "API_USERNAME='wazuh-wui' API_PASSWORD='REAL_PASSWORD' ./fix-wazuh-dashboard-api-offline.sh"
  echo
  echo "For now, the script will keep the currently configured or default user."
  API_USER_OK="${API_USER:-wazuh-wui}"
  API_PASS_OK="${API_PASS:-MyS3cr37P450r.*-}"
else
  echo "Working Wazuh API user: $API_USER_OK"
  echo "Password not printed."
fi

echo
echo "=== 7. Ensure dashboard can join manager network ==="

if docker ps --format '{{.Names}}' | grep -qx "$DASHBOARD_CONTAINER"; then
  DASH_NETWORKS="$(docker inspect "$DASHBOARD_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' || true)"
  echo "Dashboard current networks:"
  echo "$DASH_NETWORKS"

  if ! echo "$DASH_NETWORKS" | grep -qx "$MANAGER_NETWORK"; then
    echo "Connecting dashboard to manager network: $MANAGER_NETWORK"
    docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
  else
    echo "Dashboard is already connected to manager network."
  fi
fi

echo
echo "=== 8. Write corrected wazuh.yml using manager container DNS name ==="

cat > "$DASHBOARD_WAZUH_CFG" <<YAML
hosts:
  - default:
      url: https://$WAZUH_API_HOST
      port: $WAZUH_API_PORT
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

echo "New wazuh.yml written. Masked preview:"
sed -E 's/(password:[[:space:]]*).*/\1"****"/' "$DASHBOARD_WAZUH_CFG"

echo
echo "=== 9. Recreate Wazuh Dashboard with corrected config and networks ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$INDEXER_NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/$DASHBOARD_OPENSEARCH_CFG:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/$DASHBOARD_WAZUH_CFG:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  "$DASHBOARD_IMAGE"

if [ "$MANAGER_NETWORK" != "$INDEXER_NETWORK" ]; then
  echo "Connecting dashboard to manager network: $MANAGER_NETWORK"
  docker network connect "$MANAGER_NETWORK" "$DASHBOARD_CONTAINER" 2>/dev/null || true
fi

echo "Restarting dashboard once after network attach..."
docker restart "$DASHBOARD_CONTAINER"

echo "Waiting for dashboard startup..."
sleep 70

echo
echo "=== 10. Verify dashboard page ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-api-fix.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 1000 /tmp/wazuh-dashboard-api-fix.out || true
echo

if grep -qi "Wazuh dashboard server is not ready yet" /tmp/wazuh-dashboard-api-fix.out; then
  echo "ERROR: Dashboard is still not ready."
else
  echo "Dashboard is reachable and not showing not-ready message."
fi

echo
echo "=== 11. Check dashboard config inside container, masked ==="

docker exec "$DASHBOARD_CONTAINER" sh -lc '
echo "--- wazuh.yml inside dashboard ---"
sed -E "s/(password:[[:space:]]*).*/\1\"****\"/" /usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml 2>/dev/null || true
' || true

echo
echo "=== 12. Important dashboard logs ==="

docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|Wazuh API|api" || true

echo
echo "=== 13. Final guidance ==="
echo "Open Wazuh Dashboard:"
echo "http://10.50.35.186:5601/"
echo
echo "Go to Wazuh app API configuration and refresh."
echo "Expected API host:"
echo "default -> https://$WAZUH_API_HOST:$WAZUH_API_PORT"
echo
echo "If it still shows Offline, paste section 12 logs."

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
