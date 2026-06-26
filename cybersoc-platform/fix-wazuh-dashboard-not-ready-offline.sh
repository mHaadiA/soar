#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-dashboard-fix-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/fix-wazuh-dashboard-not-ready-$TS.log"
LATEST="$OUT_DIR/fix-wazuh-dashboard-not-ready-latest.log"
SUMMARY="$OUT_DIR/fix-wazuh-dashboard-not-ready-latest-summary.txt"

exec > >(tee -a "$LOG") 2>&1

INDEXER_CONTAINER="cybersoc-platform-wazuh-indexer-1"
MANAGER_CONTAINER="cybersoc-wazuh-manager-1"
DASHBOARD_CONTAINER="cybersoc-wazuh-dashboard-1"
DASHBOARD_IMAGE="wazuh/wazuh-dashboard:4.7.0"

echo "============================================================"
echo "Fix Wazuh Dashboard: server is not ready yet"
echo "============================================================"

echo
echo "=== 1. Check local Wazuh containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

echo
echo "=== 2. Check required local Docker image ==="
if ! docker image inspect "$DASHBOARD_IMAGE" >/dev/null 2>&1; then
  echo "ERROR: Docker image is not available locally: $DASHBOARD_IMAGE"
  echo
  echo "Because this server has no internet, load it from another machine:"
  echo "  docker pull wazuh/wazuh-dashboard:4.7.0"
  echo "  docker save wazuh/wazuh-dashboard:4.7.0 -o wazuh-dashboard-4.7.0.tar"
  echo "  scp wazuh-dashboard-4.7.0.tar sajjad@10.50.35.186:/home/sajjad/cybersoc-platform/"
  echo "  docker load -i wazuh-dashboard-4.7.0.tar"
  exit 1
fi

echo "Local image found: $DASHBOARD_IMAGE"

echo
echo "=== 3. Validate Manager and Indexer are running ==="

if ! docker ps --format '{{.Names}}' | grep -qx "$INDEXER_CONTAINER"; then
  echo "ERROR: Wazuh Indexer is not running: $INDEXER_CONTAINER"
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh Manager is not running: $MANAGER_CONTAINER"
  exit 1
fi

NETWORK="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
  | head -n 1
)"

INDEXER_IP="$(
  docker inspect "$INDEXER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
)"

echo "Docker network: $NETWORK"
echo "Indexer IP: $INDEXER_IP"
echo "Manager IP: $MANAGER_IP"

if [ -z "$NETWORK" ] || [ -z "$INDEXER_IP" ] || [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Docker network/IPs."
  exit 1
fi

echo
echo "=== 4. System checks ==="
echo "vm.max_map_count: $(sysctl -n vm.max_map_count 2>/dev/null || echo unknown)"
free -h || true
df -h / || true

if [ "$(sysctl -n vm.max_map_count 2>/dev/null || echo 0)" -lt 262144 ]; then
  echo "Setting vm.max_map_count=262144"
  sudo sysctl -w vm.max_map_count=262144 || true
fi

echo
echo "=== 5. Discover credential candidates without printing secrets ==="

CANDIDATES_FILE="/tmp/wazuh-indexer-credential-candidates.txt"
: > "$CANDIDATES_FILE"

add_candidate() {
  local user="$1"
  local pass="$2"

  if [ -n "$user" ] && [ -n "$pass" ]; then
    printf "%s:%s\n" "$user" "$pass" >> "$CANDIDATES_FILE"
  fi
}

# Explicit env vars take priority.
add_candidate "${INDEXER_USERNAME:-}" "${INDEXER_PASSWORD:-}"
add_candidate "${WAZUH_INDEXER_USERNAME:-}" "${WAZUH_INDEXER_PASSWORD:-}"

# Common Wazuh defaults / prior deployment attempts.
add_candidate "kibanaserver" "kibanaserver"
add_candidate "admin" "SecretPassword"
add_candidate "admin" "admin"

# Try to read variables from common env/compose files.
for f in .env .env.production backend/.env wazuh.env docker-compose*.yml wazuh*.yml; do
  [ -f "$f" ] || continue

  # Extract possible password variable values. Do not echo them.
  grep -E "INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD|DASHBOARD_PASSWORD" "$f" 2>/dev/null \
    | sed -E 's/^[[:space:]-]*//; s/export //; s/[[:space:]]+#.*$//' \
    | while IFS= read -r line; do
        val="$(echo "$line" | sed -E 's/.*[:=][[:space:]]*//; s/^["'\'']//; s/["'\'']$//')"
        [ -n "$val" ] || continue
        add_candidate "kibanaserver" "$val"
        add_candidate "admin" "$val"
      done || true
done

sort -u "$CANDIDATES_FILE" -o "$CANDIDATES_FILE"

COUNT="$(wc -l < "$CANDIDATES_FILE" | tr -d ' ')"
echo "Credential candidates prepared: $COUNT"
echo "Secrets are not printed."

echo
echo "=== 6. Test Indexer authentication ==="

INDEXER_USERNAME_OK=""
INDEXER_PASSWORD_OK=""
INDEXER_CODE=""

while IFS=: read -r user pass; do
  [ -n "$user" ] || continue
  [ -n "$pass" ] || continue

  code="$(
    curl -k -s \
      -u "$user:$pass" \
      -o /tmp/wazuh-indexer-auth.out \
      -w "%{http_code}" \
      "https://127.0.0.1:9200/" || true
  )"

  echo "Tried indexer user '$user': HTTP $code"

  if [ "$code" = "200" ]; then
    INDEXER_USERNAME_OK="$user"
    INDEXER_PASSWORD_OK="$pass"
    INDEXER_CODE="$code"
    break
  fi
done < "$CANDIDATES_FILE"

if [ -z "$INDEXER_USERNAME_OK" ]; then
  echo
  echo "ERROR: Could not authenticate to Wazuh Indexer."
  echo "Dashboard will remain 'not ready' until Indexer credentials are correct."
  echo
  echo "Find the real password:"
  echo "grep -Rni \"INDEXER_PASSWORD\\|WAZUH_INDEXER_PASSWORD\\|OPENSEARCH_PASSWORD\\|DASHBOARD_PASSWORD\\|kibanaserver\\|SecretPassword\" docker-compose*.yml .env* wazuh* backend/.env 2>/dev/null"
  echo
  echo "Then rerun:"
  echo "INDEXER_USERNAME='kibanaserver' INDEXER_PASSWORD='REAL_PASSWORD' ./fix-wazuh-dashboard-not-ready-offline.sh"
  echo
  echo "Indexer response preview:"
  head -c 500 /tmp/wazuh-indexer-auth.out || true
  echo
  exit 1
fi

echo "Valid Indexer credential found for user: $INDEXER_USERNAME_OK"
echo "Password is not printed."

echo
echo "=== 7. Check Indexer cluster health ==="
curl -k -s \
  -u "$INDEXER_USERNAME_OK:$INDEXER_PASSWORD_OK" \
  "https://127.0.0.1:9200/_cluster/health?pretty" \
  | tee /tmp/wazuh-indexer-health.out || true

echo
echo "=== 8. Prepare Wazuh API credentials ==="

API_USERNAME_OK="${API_USERNAME:-${WAZUH_API_USERNAME:-wazuh-wui}}"
API_PASSWORD_OK="${API_PASSWORD:-${WAZUH_API_PASSWORD:-MyS3cr37P450r.*-}}"

echo "Wazuh API username candidate: $API_USERNAME_OK"
echo "Wazuh API password: not printed"

API_CODE="$(
  curl -k -s \
    -u "$API_USERNAME_OK:$API_PASSWORD_OK" \
    -o /tmp/wazuh-api-auth.out \
    -w "%{http_code}" \
    "https://127.0.0.1:55000/security/user/authenticate" || true
)"

echo "Wazuh Manager API auth HTTP: $API_CODE"
head -c 300 /tmp/wazuh-api-auth.out || true
echo

if [ "$API_CODE" != "200" ]; then
  echo "WARNING: Wazuh API auth failed with current API credentials."
  echo "Dashboard may still load, but Wazuh app plugin may show API errors."
  echo "You can rerun with:"
  echo "API_USERNAME='REAL_API_USER' API_PASSWORD='REAL_API_PASSWORD' ./fix-wazuh-dashboard-not-ready-offline.sh"
fi

echo
echo "=== 9. Backup old dashboard config/container info ==="

mkdir -p "$BACKUP_DIR/docker-inspect"

docker inspect "$DASHBOARD_CONTAINER" > "$BACKUP_DIR/docker-inspect/$DASHBOARD_CONTAINER.inspect.json" 2>/dev/null || true

if [ -f wazuh-dashboard-config/opensearch_dashboards.yml ]; then
  cp wazuh-dashboard-config/opensearch_dashboards.yml "$BACKUP_DIR/opensearch_dashboards.yml.bak"
fi

if [ -f wazuh-dashboard-config/wazuh/wazuh.yml ]; then
  cp wazuh-dashboard-config/wazuh/wazuh.yml "$BACKUP_DIR/wazuh.yml.bak"
fi

echo
echo "=== 10. Write clean Wazuh Dashboard config ==="

mkdir -p wazuh-dashboard-config/wazuh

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

echo "Config written:"
echo "- wazuh-dashboard-config/opensearch_dashboards.yml"
echo "- wazuh-dashboard-config/wazuh/wazuh.yml"

echo
echo "=== 11. Recreate only Wazuh Dashboard container ==="

docker rm -f "$DASHBOARD_CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$DASHBOARD_CONTAINER" \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 0.0.0.0:5601:5601 \
  -v "$PWD/wazuh-dashboard-config/opensearch_dashboards.yml:/usr/share/wazuh-dashboard/config/opensearch_dashboards.yml:ro" \
  -v "$PWD/wazuh-dashboard-config/wazuh/wazuh.yml:/usr/share/wazuh-dashboard/data/wazuh/config/wazuh.yml:ro" \
  "$DASHBOARD_IMAGE"

echo "Waiting for dashboard startup..."
sleep 45

echo
echo "=== 12. Wait for readiness ==="

READY="no"
LAST_CODE=""

for i in $(seq 1 48); do
  LAST_CODE="$(
    curl -s \
      -o /tmp/wazuh-dashboard-page.out \
      -w "%{http_code}" \
      "http://127.0.0.1:5601/" || true
  )"

  echo "Attempt $i/48: HTTP $LAST_CODE"

  if grep -qi "Wazuh dashboard server is not ready yet" /tmp/wazuh-dashboard-page.out 2>/dev/null; then
    echo "Still says not ready..."
  else
    if grep -Eiq "Wazuh|OpenSearch Dashboards|login|Loading" /tmp/wazuh-dashboard-page.out 2>/dev/null; then
      READY="yes"
      break
    fi
  fi

  sleep 10
done

echo
echo "=== 13. Dashboard page preview ==="
head -c 1200 /tmp/wazuh-dashboard-page.out || true
echo

echo
echo "=== 14. Important dashboard log lines ==="
docker logs --tail 500 "$DASHBOARD_CONTAINER" 2>&1 | \
  grep -Ei "error|fatal|exception|security_exception|authentication|forbidden|certificate|unable|issuer|ECONN|No living|not ready|opensearch|indexer|wazuh api|plugin" || true

echo
echo "=== 15. Full dashboard logs tail ==="
docker logs --tail 160 "$DASHBOARD_CONTAINER" || true

echo
echo "=== 16. Update CyberSOC integration registry if available ==="

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

if $COMPOSE ps postgres >/dev/null 2>&1; then
  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL || true
create table if not exists soc_integration_config (
  integration_id text primary key,
  integration_name text not null,
  integration_type text not null,
  base_url text,
  status text not null default 'not_configured',
  health_state text not null default 'unknown',
  secret_required boolean not null default false,
  secret_configured boolean not null default false,
  last_checked_at timestamptz,
  last_success_at timestamptz,
  warning text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into soc_integration_config (
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  last_checked_at,
  warning,
  notes,
  updated_at
)
values (
  'wazuh-dashboard',
  'Wazuh Dashboard / Analyst Console',
  'analyst_console',
  'http://10.50.35.186:5601',
  case when '$READY' = 'yes' then 'configured' else 'partial' end,
  case when '$READY' = 'yes' then 'healthy' else 'watch' end,
  true,
  true,
  now(),
  case when '$READY' = 'yes' then null else 'Dashboard container is running but still not ready. Review logs and credentials.' end,
  'Primary analyst console for Wazuh alerts, agents, vulnerability detection, SCA, FIM, rules, decoders, and log analysis.',
  now()
)
on conflict (integration_id) do update set
  base_url = excluded.base_url,
  status = excluded.status,
  health_state = excluded.health_state,
  secret_configured = excluded.secret_configured,
  last_checked_at = now(),
  warning = excluded.warning,
  notes = excluded.notes,
  updated_at = now();

select integration_id, integration_name, base_url, status, health_state, warning
from soc_integration_config
where integration_id = 'wazuh-dashboard';
SQL
fi

cat > "$SUMMARY" <<SUMMARY
Wazuh Dashboard repair summary

Ready:
$READY

Last dashboard HTTP code:
$LAST_CODE

Dashboard URL:
http://10.50.35.186:5601/

Containers:
- $INDEXER_CONTAINER
- $MANAGER_CONTAINER
- $DASHBOARD_CONTAINER

Docker network:
$NETWORK

Indexer auth user:
$INDEXER_USERNAME_OK

Wazuh API user:
$API_USERNAME_OK

Secrets:
Not printed. Stored only in server-side dashboard config files.

If still not ready:
Review the important dashboard log lines in:
$LATEST

Rollback:
docker rm -f $DASHBOARD_CONTAINER
Restore configs from:
$BACKUP_DIR
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$READY" = "yes" ]; then
  echo "SUCCESS: Wazuh Dashboard appears ready."
  echo "Open: http://10.50.35.186:5601/"
else
  echo "NOT READY: Wazuh Dashboard is still not ready."
  echo
  echo "Please paste only the output from section 14 above:"
  echo "Important dashboard log lines"
fi
echo
echo "Summary: $SUMMARY"
echo "Log: $LATEST"
echo "============================================================"
