#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/restore-real-app-root-$TS.log"
LATEST="$OUT_DIR/restore-real-app-root-latest.log"

exec > >(tee -a "$LOG") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "Restore real CyberSOC app as production root"
echo "============================================================"

echo
echo "=== 1. Preserve current generated UI as prototype ==="
mkdir -p frontend-worldclass-prototype

if [ -d frontend-worldclass-ui ]; then
  rm -rf frontend-worldclass-prototype/current
  cp -a frontend-worldclass-ui frontend-worldclass-prototype/current
  echo "Saved generated UI prototype to frontend-worldclass-prototype/current"
fi

echo
echo "=== 2. Disable static worldclass UI compose override from production root ==="

cat > docker-compose.ui-prototype.yml <<'YAML'
services:
  frontend:
    volumes:
      - ./frontend-worldclass-prototype/current:/usr/share/nginx/html/cybersoc-prototype:ro
YAML

echo
echo "=== 3. Recreate frontend WITHOUT docker-compose.worldclass-ui.yml ==="
$COMPOSE up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 4. Verify root app and prototype route ==="

curl -k -s -o /tmp/root-ui.out -w "root / HTTP %{http_code} bytes %{size_download}\n" https://127.0.0.1/ || true
head -c 300 /tmp/root-ui.out || true
echo

echo
echo "=== 5. Check whether classic app bundle modules are visible ==="
docker exec cybersoc-platform-frontend-1 sh -lc '
grep -R "Asset Management\|Settings\|User Management\|Threat Hunting\|Incidents\|Alerts" /usr/share/nginx/html 2>/dev/null | head -20 || true
'

echo
echo "============================================================"
echo "RESULT"
echo "============================================================"
echo "The real CyberSOC app should now be root:"
echo "https://10.50.35.186/"
echo
echo "The generated UI should be treated only as prototype/reference."
echo "Do not use docker-compose.worldclass-ui.yml for production root anymore."
echo "============================================================"

cp "$LOG" "$LATEST"
