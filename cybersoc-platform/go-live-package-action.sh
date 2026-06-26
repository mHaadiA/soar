#!/usr/bin/env bash
set -e

ITEM_ID="$1"
ACTION="$2"
ACTOR="${3:-SOC Manager}"
NOTE="${4:-Updated by go-live-package-action.sh}"

if [ -z "$ITEM_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./go-live-package-action.sh GLP-001 ready|pending|blocked|signoff actor note"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  ready)
    SQL_SET="status = 'ready', evidence_summary = '$NOTE', updated_at = now()"
    ;;
  pending)
    SQL_SET="status = 'pending', evidence_summary = '$NOTE', updated_at = now()"
    ;;
  blocked)
    SQL_SET="status = 'blocked', evidence_summary = '$NOTE', updated_at = now()"
    ;;
  signoff)
    SQL_SET="signed_off_by = '$ACTOR', signed_off_at = now(), evidence_summary = coalesce(evidence_summary,'') || E'\nSignoff: $NOTE', updated_at = now()"
    ;;
  *)
    echo "Invalid action. Use ready, pending, blocked, or signoff."
    exit 1
    ;;
esac

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_go_live_package
set $SQL_SET
where id = '$ITEM_ID';

select id, package_area, package_item, status, owner_name, signed_off_by, signed_off_at, evidence_summary
from soc_go_live_package
where id = '$ITEM_ID';
SQL
