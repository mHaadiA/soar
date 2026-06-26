#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "Applying CyberSOC frontend UI bridge..."

if ! docker ps --format '{{.Names}}' | grep -qx "$FRONTEND_CONTAINER"; then
  echo "ERROR: frontend container is not running: $FRONTEND_CONTAINER"
  exit 1
fi

docker exec "$FRONTEND_CONTAINER" sh -lc '
mkdir -p /usr/share/nginx/html/cybersoc-management
mkdir -p /usr/share/nginx/html/cybersoc-ui
mkdir -p /usr/share/nginx/html/cybersoc-data
'

docker cp ui-bridge/management-index.html "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-management/index.html
docker cp ui-bridge/cybersoc-command-bridge.js "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-ui/cybersoc-command-bridge.js
docker cp ui-published/scorecards.json "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-data/scorecards.json

docker exec "$FRONTEND_CONTAINER" sh -lc '
if [ -f /usr/share/nginx/html/index.html ]; then
  if ! grep -q "cybersoc-command-bridge.js" /usr/share/nginx/html/index.html; then
    cp /usr/share/nginx/html/index.html /usr/share/nginx/html/index.html.before-ui-bridge
    sed -i "s#</body>#<script src=\"/cybersoc-ui/cybersoc-command-bridge.js?v=day20day29\"></script></body>#" /usr/share/nginx/html/index.html
  fi
else
  echo "WARNING: /usr/share/nginx/html/index.html not found"
fi
'

echo "Frontend UI bridge applied."
