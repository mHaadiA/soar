#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/siem-soar-wazuh-ui"
BACKUP_DIR="backups/siem-soar-ui-8088-no-redirect-$TS"
APP_DIR="siem-soar-wazuh-ui"
COMPOSE_FILE="docker-compose.siem-soar-wazuh-ui.yml"
CONTAINER_NAME="cybersoc-siem-soar-wazuh-ui"

mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$APP_DIR"

LOG="$OUT_DIR/fix-8088-no-redirect-$TS.log"
LATEST="$OUT_DIR/fix-8088-no-redirect-latest.log"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Fix SIEM/SOAR UI on port 8088 - remove old UI redirect"
echo "============================================================"

echo
echo "=== 1. Current containers using 8088 / SIEM UI ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei '8088|siem|soar|frontend|cybersoc-siem' || true

echo
echo "=== 2. Current curl result before fix ==="
curl -s -I http://127.0.0.1:8088/ || true
echo

echo
echo "=== 3. Backup current UI and compose files ==="
if [ -d "$APP_DIR" ]; then
  cp -a "$APP_DIR" "$BACKUP_DIR/$APP_DIR.bak"
fi

if [ -f "$COMPOSE_FILE" ]; then
  cp "$COMPOSE_FILE" "$BACKUP_DIR/$COMPOSE_FILE.bak"
fi

echo
echo "=== 4. Ensure unique SIEM/SOAR UI page exists ==="

if [ ! -f "$APP_DIR/index.html" ]; then
  cat > "$APP_DIR/index.html" <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Wazuh SIEM/SOAR Command Center</title>
  <style>
    body { margin:0; background:#020617; color:#e2e8f0; font-family:Arial,sans-serif; }
    .wrap { min-height:100vh; display:grid; place-items:center; padding:32px; }
    .card { max-width:960px; border:1px solid rgba(34,211,238,.25); background:#0f172a; border-radius:28px; padding:34px; box-shadow:0 30px 90px rgba(0,0,0,.45); }
    .pill { display:inline-block; border:1px solid rgba(34,211,238,.35); color:#67e8f9; border-radius:999px; padding:6px 12px; font-size:12px; letter-spacing:.18em; text-transform:uppercase; }
    h1 { margin:14px 0 8px; font-size:36px; }
    p { color:#94a3b8; line-height:1.6; }
    a { color:#22d3ee; font-weight:700; margin-right:16px; }
  </style>
</head>
<body>
  <div class="wrap">
    <div class="card">
      <div class="pill">New UI - Port 8088</div>
      <h1>CyberSOC Wazuh SIEM/SOAR Command Center</h1>
      <p>This is the separate SIEM/SOAR UI. Existing CyberSOC UI is unchanged.</p>
      <p>
        <a href="http://10.50.35.186:5601/" target="_blank">Open Wazuh</a>
        <a href="http://10.50.35.186:3002/" target="_blank">Open Grafana</a>
        <a href="https://10.50.35.186/" target="_blank">Existing CyberSOC UI</a>
      </p>
    </div>
  </div>
</body>
</html>
HTML
fi

echo
echo "=== 5. Write standalone Nginx config with no redirect ==="

cat > "$APP_DIR/nginx-standalone.conf" <<'NGINX'
worker_processes auto;

events {
  worker_connections 1024;
}

http {
  include /etc/nginx/mime.types;
  default_type application/octet-stream;

  access_log /var/log/nginx/access.log;
  error_log /var/log/nginx/error.log warn;

  sendfile on;
  keepalive_timeout 65;

  server {
    listen 80 default_server;
    server_name _;

    absolute_redirect off;
    port_in_redirect off;
    server_name_in_redirect off;

    root /usr/share/nginx/html;
    index index.html;

    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
    add_header Referrer-Policy strict-origin-when-cross-origin always;
    add_header Cache-Control "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0" always;

    location = /healthz {
      add_header Content-Type text/plain;
      return 200 "siem-soar-wazuh-ui ok\n";
    }

    location /api/ {
      proxy_pass http://cybersoc-platform-backend-1:3001/api/;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_connect_timeout 10s;
      proxy_send_timeout 60s;
      proxy_read_timeout 60s;
    }

    location / {
      try_files $uri $uri/ /index.html;
    }
  }
}
NGINX

echo
echo "=== 6. Select local Nginx image ==="

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"
NGINX_IMAGE=""

for candidate in nginx:alpine nginx:latest "$(docker inspect "$FRONTEND_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true)"; do
  [ -n "$candidate" ] || continue
  if docker image inspect "$candidate" >/dev/null 2>&1; then
    NGINX_IMAGE="$candidate"
    break
  fi
done

if [ -z "$NGINX_IMAGE" ]; then
  echo "ERROR: No local Nginx image found."
  exit 1
fi

echo "Using image: $NGINX_IMAGE"

echo
echo "=== 7. Detect CyberSOC Docker network ==="

NETWORK="$(
  docker inspect cybersoc-platform-backend-1 \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-platform-frontend-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect CyberSOC Docker network."
  exit 1
fi

echo "Using network: $NETWORK"

echo
echo "=== 8. Rewrite compose file to force standalone Nginx ==="

cat > "$COMPOSE_FILE" <<YAML
services:
  siem-soar-wazuh-ui:
    image: ${NGINX_IMAGE}
    container_name: ${CONTAINER_NAME}
    restart: unless-stopped
    command: ["nginx", "-c", "/etc/nginx/nginx.conf", "-g", "daemon off;"]
    ports:
      - "0.0.0.0:8088:80"
    volumes:
      - ./siem-soar-wazuh-ui:/usr/share/nginx/html:ro
      - ./siem-soar-wazuh-ui/nginx-standalone.conf:/etc/nginx/nginx.conf:ro
    networks:
      - cybersoc_network

networks:
  cybersoc_network:
    external: true
    name: ${NETWORK}
YAML

echo
echo "=== 9. Recreate only the new SIEM/SOAR UI container ==="

docker rm -f "$CONTAINER_NAME" 2>/dev/null || true
docker compose -f "$COMPOSE_FILE" up -d

sleep 8

echo
echo "=== 10. Verify port 8088 after fix ==="

echo "--- docker ps ---"
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei '8088|siem|soar|frontend|cybersoc-siem' || true

echo
echo "--- curl headers ---"
curl -s -I http://127.0.0.1:8088/ || true

echo
echo "--- page title check ---"
curl -s http://127.0.0.1:8088/ | grep -o "CyberSOC Wazuh SIEM/SOAR Command Center" | head -1 || true

echo
echo "--- healthz ---"
curl -s -i http://127.0.0.1:8088/healthz || true

echo
echo "=== 11. If browser still redirects ==="
echo "Open in Incognito/Private window or clear cached redirect for 10.50.35.186:8088."
echo "Also test with:"
echo "curl -I http://10.50.35.186:8088/"

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Fix completed."
echo "Open new UI:"
echo "http://10.50.35.186:8088/"
echo
echo "Existing UI remains:"
echo "https://10.50.35.186/"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
