#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

if [ -x ./publish-worldclass-ui-data.sh ]; then
  ./publish-worldclass-ui-data.sh || true
fi

if [ -x ./publish-ui-operational-extensions.sh ]; then
  ./publish-ui-operational-extensions.sh || true
fi

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.worldclass-ui.yml \
  up -d --force-recreate frontend
