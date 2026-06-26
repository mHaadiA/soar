#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/restore-production-root-$TS.log"
SUMMARY="$OUT_DIR/restore-production-root-$TS-summary.txt"
LATEST="$OUT_DIR/restore-production-root-latest.log"
LATEST_SUMMARY="$OUT_DIR/restore-production-root-latest-summary.txt"

finish() {
  RC=$?

  {
    echo "CyberSOC production root restore summary"
    echo "Generated: $(date)"
    echo "Exit code: $RC"
    echo "Full log: $LOG"
    echo
    echo "Last 120 lines:"
    tail -n 120 "$LOG" 2>/dev/null || true
  } > "$SUMMARY"

  cp "$LOG" "$LATEST" 2>/dev/null || true
  cp "$SUMMARY" "$LATEST_SUMMARY" 2>/dev/null || true

  echo
  echo "Review log: $LATEST"
  echo "Summary: $LATEST_SUMMARY"

  exit "$RC"
}

trap finish EXIT
exec > >(tee -a "$LOG") 2>&1

COMPOSE_BASE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "============================================================"
echo "Restore CyberSOC real app as production root"
echo "============================================================"

echo
echo "=== 1. Preserve current generated/static UI as prototype ==="

mkdir -p frontend-prototypes

if [ -d frontend-worldclass-ui ]; then
  rm -rf frontend-prototypes/worldclass-ui-$TS
  cp -a frontend-worldclass-ui frontend-prototypes/worldclass-ui-$TS
  rm -rf frontend-prototypes/current
  cp -a frontend-worldclass-ui frontend-prototypes/current
  echo "Saved current static UI to:"
  echo "frontend-prototypes/worldclass-ui-$TS"
  echo "frontend-prototypes/current"
else
  echo "frontend-worldclass-ui not found; nothing to preserve."
fi

echo
echo "=== 2. Create prototype-only compose override ==="

cat > docker-compose.prototype-ui.yml <<'YAML'
services:
  frontend:
    volumes:
      - ./frontend-prototypes/current:/usr/share/nginx/html/cybersoc-prototype:ro
YAML

echo
echo "=== 3. Recreate frontend WITHOUT static worldclass root override ==="

$COMPOSE_BASE up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 4. Verify root UI ==="

curl -k -s -o /tmp/cybersoc-root.out \
  -w "root https://127.0.0.1/ HTTP %{http_code} bytes %{size_download}\n" \
  https://127.0.0.1/ || true

head -c 500 /tmp/cybersoc-root.out || true
echo

echo
echo "=== 5. Check frontend bundle for real module labels ==="

docker exec "$FRONTEND_CONTAINER" sh -lc '
grep -R "Asset Management\|Settings\|Alerts\|Incidents\|Threat Hunting\|User Management\|Reports" /usr/share/nginx/html 2>/dev/null | head -30 || true
'

echo
echo "=== 6. Optional: verify prototype files exist if preserved ==="

if [ -d frontend-prototypes/current ]; then
  ls -lh frontend-prototypes/current | head
else
  echo "No prototype directory found."
fi

echo
echo "============================================================"
echo "RESULT"
echo "============================================================"
echo "Production root should now be the real CyberSOC app:"
echo "https://10.50.35.186/"
echo
echo "Static generated UI is prototype/reference only:"
echo "/cybersoc-prototype if mounted later with docker-compose.prototype-ui.yml"
echo
echo "Do not use docker-compose.worldclass-ui.yml as production root."
echo "============================================================"
