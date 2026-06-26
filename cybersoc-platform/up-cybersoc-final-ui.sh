#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./publish-final-ui-data.sh

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.final-ui.yml \
  up -d --force-recreate frontend
