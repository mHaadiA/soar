#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/cybersoc-command-center"
BACKUP_DIR="backups/cybersoc-8088-api-502-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/fix-cybersoc-8088-api-502-$TS.log"
LATEST="$OUT_DIR/fix-cybersoc-8088-api-502-latest.log"

exec > >(tee -a "$LOG") 2>&1

API_CONTAINER="cybersoc-command-center-api"
UI_CONTAINER="cybersoc-siem-soar-wazuh-ui"
COMPOSE_FILE="docker-compose.cybersoc-command-center.yml"

API_DIR="cybersoc-command-center-api"
DATA_DIR="cybersoc-command-center-data"
UI_DIR="siem-soar-wazuh-ui"

OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

echo "============================================================"
echo "Fix CyberSOC 8088 API 502 / Restarting"
echo "============================================================"

echo
echo "=== 1. Current containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'cybersoc-command|8088|wazuh|manager|indexer' || true

echo
echo "=== 2. Current API logs ==="
docker logs --tail 200 "$API_CONTAINER" 2>&1 | tee "$BACKUP_DIR/api-logs-before.txt" || true

echo
echo "=== 3. Validate required files ==="

for f in "$API_DIR/server.js" "$UI_DIR/nginx-standalone.conf" "$OPENSEARCH_CFG" "$WAZUH_CFG"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: Missing required file: $f"
    exit 1
  fi
done

mkdir -p "$DATA_DIR"
chmod 777 "$DATA_DIR" || true

echo "Required files exist."

echo
echo "=== 4. Detect images and network ==="

API_IMAGE="$(
  docker inspect "$API_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true
)"

if [ -z "$API_IMAGE" ]; then
  API_IMAGE="cybersoc-platform-backend"
fi

UI_IMAGE="$(
  docker inspect "$UI_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true
)"

if [ -z "$UI_IMAGE" ]; then
  UI_IMAGE="cybersoc-platform-frontend"
fi

NETWORK="$(
  docker inspect cybersoc-wazuh-manager-1 \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-platform-wazuh-indexer-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect Docker network."
  docker network ls
  exit 1
fi

echo "API image: $API_IMAGE"
echo "UI image: $UI_IMAGE"
echo "Network: $NETWORK"

echo
echo "=== 5. Backup and rewrite compose with forced Node entrypoint ==="

[ -f "$COMPOSE_FILE" ] && cp "$COMPOSE_FILE" "$BACKUP_DIR/$COMPOSE_FILE.bak"

cat > "$COMPOSE_FILE" <<YAML
services:
  cybersoc-command-center-api:
    image: ${API_IMAGE}
    container_name: ${API_CONTAINER}
    restart: unless-stopped
    user: "0:0"
    working_dir: /app
    entrypoint: ["node"]
    command: ["/app/server.js"]
    environment:
      PORT: "8099"
      DATA_DIR: "/data"
      INDEXER_CONFIG: "/config/opensearch_dashboards.yml"
      WAZUH_CONFIG: "/config/wazuh.yml"
      WAZUH_API_URL: "https://cybersoc-wazuh-manager-1:55000"
      INDEXER_URL: "https://cybersoc-platform-wazuh-indexer-1:9200"
    volumes:
      - ./cybersoc-command-center-api:/app:ro
      - ./cybersoc-command-center-data:/data:rw
      - ./wazuh-dashboard-config/opensearch_dashboards.yml:/config/opensearch_dashboards.yml:ro
      - ./wazuh-dashboard-config/wazuh/wazuh.yml:/config/wazuh.yml:ro
    networks:
      - cybersoc_network
    healthcheck:
      disable: true

  siem-soar-wazuh-ui:
    image: ${UI_IMAGE}
    container_name: ${UI_CONTAINER}
    restart: unless-stopped
    entrypoint: ["nginx"]
    command: ["-c", "/etc/nginx/nginx.conf", "-g", "daemon off;"]
    ports:
      - "0.0.0.0:8088:80"
    volumes:
      - ./siem-soar-wazuh-ui:/usr/share/nginx/html:ro
      - ./siem-soar-wazuh-ui/nginx-standalone.conf:/etc/nginx/nginx.conf:ro
    depends_on:
      - cybersoc-command-center-api
    networks:
      - cybersoc_network
    healthcheck:
      disable: true

networks:
  cybersoc_network:
    external: true
    name: ${NETWORK}
YAML

echo
echo "=== 6. Syntax-check API server with selected image ==="

docker run --rm \
  --entrypoint node \
  -v "$PWD/$API_DIR:/app:ro" \
  "$API_IMAGE" \
  --check /app/server.js

echo "API server syntax OK."

echo
echo "=== 7. Recreate 8088 stack ==="

docker rm -f "$API_CONTAINER" "$UI_CONTAINER" 2>/dev/null || true

docker compose -f "$COMPOSE_FILE" up -d

echo "Waiting for startup..."
sleep 20

echo
echo "=== 8. Verify containers ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'cybersoc-command|8088|wazuh|manager|indexer' || true

echo
echo "=== 9. API logs after restart ==="
docker logs --tail 200 "$API_CONTAINER" 2>&1 | tee "$BACKUP_DIR/api-logs-after.txt" || true

echo
echo "=== 10. Verify API through 8088 ==="

echo "--- UI health ---"
curl -s -i http://127.0.0.1:8088/healthz | head -20 || true

echo
echo "--- API health ---"
curl -s -i http://127.0.0.1:8088/cybersoc-api/health | head -60 || true

echo
echo "--- API overview preview ---"
curl -s http://127.0.0.1:8088/cybersoc-api/overview | head -c 2500 || true
echo

echo
echo "=== 11. Final result ==="

API_CODE="$(curl -s -o /tmp/cybersoc-api-health.out -w "%{http_code}" http://127.0.0.1:8088/cybersoc-api/health || true)"
UI_CODE="$(curl -s -o /tmp/cybersoc-ui-health.out -w "%{http_code}" http://127.0.0.1:8088/healthz || true)"

echo "UI HTTP: $UI_CODE"
echo "API HTTP: $API_CODE"

cp "$LOG" "$LATEST"

echo
echo "============================================================"
if [ "$UI_CODE" = "200" ] && [ "$API_CODE" = "200" ]; then
  echo "SUCCESS: 8088 UI and CyberSOC API are working."
  echo
  echo "Open:"
  echo "http://10.50.35.186:8088/"
else
  echo "FAILED/PARTIAL: API still not healthy."
  echo
  echo "Paste this output next:"
  echo "docker logs --tail 300 $API_CONTAINER"
  echo "docker inspect $API_CONTAINER --format '{{json .Config.Entrypoint}} {{json .Config.Cmd}}'"
fi
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"

if [ "$API_CODE" != "200" ]; then
  exit 1
fi
