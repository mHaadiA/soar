#!/bin/bash
###############################################################################
# CyberSOC — secret rotation helper
#
# Rotates the application-controlled secrets in a deployment .env file. By default
# it rotates JWT_SECRET and SESSION_SECRET (stateless — safe to rotate any time;
# note that rotating JWT_SECRET invalidates all existing login sessions).
#
# Usage:
#   scripts/rotate-secrets.sh [--env PATH] [--app] [--tools] [--postgres] [--all] [--yes]
#
#   --env PATH    Path to the .env file (default: /opt/cybersoc/.env, or ./.env if present)
#   --app         Rotate JWT_SECRET, SESSION_SECRET (default if no scope given)
#   --tools       Rotate GRAFANA/MISP/THEHIVE secrets (requires re-provisioning those tools)
#   --postgres    Rotate POSTGRES_PASSWORD and ALTER it in the running postgres container
#   --all         --app + --tools + --postgres
#   --yes         Do not prompt for confirmation
#
# For production, prefer a real secrets manager (Vault, AWS/GCP Secrets Manager);
# see SECRETS_MANAGEMENT.md. Wazuh indexer/API/dashboard passwords cannot be
# rotated by editing .env alone — see the "Wazuh" section of that document.
###############################################################################
set -euo pipefail

ENV_FILE=""
DO_APP=false
DO_TOOLS=false
DO_POSTGRES=false
ASSUME_YES=false
COMPOSE_FILE="docker-compose.production.yml"

while [ $# -gt 0 ]; do
  case "$1" in
    --env) ENV_FILE="$2"; shift 2 ;;
    --app) DO_APP=true; shift ;;
    --tools) DO_TOOLS=true; shift ;;
    --postgres) DO_POSTGRES=true; shift ;;
    --all) DO_APP=true; DO_TOOLS=true; DO_POSTGRES=true; shift ;;
    --yes|-y) ASSUME_YES=true; shift ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 1 ;;
  esac
done

# Default scope: app secrets only.
if ! $DO_APP && ! $DO_TOOLS && ! $DO_POSTGRES; then
  DO_APP=true
fi

# Resolve the env file.
if [ -z "$ENV_FILE" ]; then
  if [ -f "/opt/cybersoc/.env" ]; then
    ENV_FILE="/opt/cybersoc/.env"
  elif [ -f "./.env" ]; then
    ENV_FILE="./.env"
  else
    echo "Could not find a .env file. Pass one with --env PATH." >&2
    exit 1
  fi
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "Env file not found: $ENV_FILE" >&2
  exit 1
fi

command -v openssl >/dev/null 2>&1 || { echo "openssl is required." >&2; exit 1; }

gen() { openssl rand -base64 "${1:-48}" | tr -d '/+='; }

# replace_or_append KEY VALUE FILE — set KEY=VALUE, replacing an existing line.
replace_or_append() {
  local key="$1" value="$2" file="$3"
  if grep -qE "^${key}=" "$file"; then
    # Use a non-/ delimiter; values are base64 with /+= stripped so | is safe.
    sed -i "s|^${key}=.*|${key}=${value}|" "$file"
  else
    printf '%s=%s\n' "$key" "$value" >> "$file"
  fi
}

echo "Rotating secrets in: $ENV_FILE"
echo "  app=$DO_APP tools=$DO_TOOLS postgres=$DO_POSTGRES"
if ! $ASSUME_YES; then
  read -r -p "Proceed? This will rewrite the file (a backup is taken). [y/N] " reply
  case "$reply" in y|Y|yes|YES) ;; *) echo "Aborted."; exit 0 ;; esac
fi

# Always back up first.
backup="${ENV_FILE}.backup.$(date +%Y%m%d%H%M%S)"
cp "$ENV_FILE" "$backup"
chmod 600 "$backup"
echo "Backup written to $backup"

if $DO_APP; then
  replace_or_append JWT_SECRET "$(gen 48)" "$ENV_FILE"
  replace_or_append SESSION_SECRET "$(gen 48)" "$ENV_FILE"
  echo "Rotated JWT_SECRET, SESSION_SECRET (existing user sessions are now invalidated)."
fi

if $DO_TOOLS; then
  replace_or_append GRAFANA_ADMIN_PASSWORD "$(gen 24)" "$ENV_FILE"
  replace_or_append MISP_ADMIN_PASSWORD "$(gen 18)Aa1!" "$ENV_FILE"
  replace_or_append MISP_DB_PASSWORD "$(gen 24)" "$ENV_FILE"
  replace_or_append MISP_DB_ROOT_PASSWORD "$(gen 24)" "$ENV_FILE"
  replace_or_append THEHIVE_SECRET "$(gen 48)" "$ENV_FILE"
  echo "Rotated GRAFANA/MISP/THEHIVE secrets."
  echo "  WARNING: Grafana/MISP store these on first init. Changing them on an existing"
  echo "  deployment requires updating those tools' own user records (or re-init)."
fi

if $DO_POSTGRES; then
  new_pg="$(gen 24)"
  # Try to ALTER the live database role first so .env and DB stay in sync.
  pg_user="$(grep -E '^POSTGRES_USER=' "$ENV_FILE" | cut -d= -f2- || true)"
  pg_user="${pg_user:-cybersoc}"
  if command -v docker >/dev/null 2>&1 && docker compose -f "$COMPOSE_FILE" ps postgres >/dev/null 2>&1; then
    echo "Altering postgres role '$pg_user' in the running container..."
    docker compose -f "$COMPOSE_FILE" exec -T postgres \
      psql -U "$pg_user" -c "ALTER USER \"$pg_user\" WITH PASSWORD '${new_pg}';" || {
        echo "Failed to ALTER USER. Leaving .env unchanged for POSTGRES_PASSWORD." >&2
        new_pg=""
      }
  else
    echo "postgres container not detected; updating .env only. You MUST run:"
    echo "  ALTER USER \"$pg_user\" WITH PASSWORD '<new>';   on your database."
  fi
  if [ -n "$new_pg" ]; then
    replace_or_append POSTGRES_PASSWORD "$new_pg" "$ENV_FILE"
    # Keep a discrete-vars DATABASE_URL in sync if present and pointing at the bundled db.
    if grep -qE '^DATABASE_URL=postgresql://' "$ENV_FILE"; then
      pg_db="$(grep -E '^POSTGRES_DB=' "$ENV_FILE" | cut -d= -f2- || true)"; pg_db="${pg_db:-cybersoc_db}"
      replace_or_append DATABASE_URL "postgresql://${pg_user}:${new_pg}@postgres:5432/${pg_db}" "$ENV_FILE"
    fi
    echo "Rotated POSTGRES_PASSWORD."
  fi
fi

chmod 600 "$ENV_FILE"

echo ""
echo "Done. Restart services to pick up the new secrets:"
echo "  docker compose -f $COMPOSE_FILE up -d"
echo "If only app secrets changed, restarting the backend is enough:"
echo "  docker compose -f $COMPOSE_FILE up -d backend"
