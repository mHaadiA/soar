#!/usr/bin/env bash
set -euo pipefail
gen() { openssl rand -base64 32 | head -c 24; }
cat << ENV > .env
DOMAIN=soc.local
TZ=UTC
DEV_MODE=true
KC_ADMIN_PASSWORD=$(gen)
KC_DB_PASSWORD=$(gen)
WAZUH_PASSWORD=$(gen)
MISP_ADMIN_PASSWORD=$(gen)
SNIPEIT_DB_PASSWORD=$(gen)
SNIPEIT_APP_KEY=$(openssl rand -base64 48 | head -c 32)
SHUFFLE_ADMIN_PASSWORD=$(gen)
GREENBONE_DB_PASS=$(gen)
GRAFANA_ADMIN_PASS=$(gen)
NEXTAUTH_SECRET=$(gen)
ACME_EMAIL=admin@soc.local
ENV
echo "✅ .env generated securely"
