#!/usr/bin/env bash
set -e

BLOCK_ID="$1"
ACTION="$2"
ACTOR="${3:-soc-manager}"
NOTE="${4:-No note provided}"

if [ -z "$BLOCK_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./blocklist-action.sh BLOCK_ID approve|implement|reject|rollback actor note"
  exit 1
fi

case "$ACTION" in
  approve)
    SQL_SET="approval_status = 'approved', approved_by = '$ACTOR', approved_at = now()"
    ;;
  implement)
    SQL_SET="block_status = 'applied', implemented_by = '$ACTOR', implemented_at = now(), rollback_notes = coalesce(rollback_notes,'') || E'\n[implemented] $NOTE'"
    ;;
  reject)
    SQL_SET="approval_status = 'rejected', rollback_notes = coalesce(rollback_notes,'') || E'\n[rejected] $NOTE'"
    ;;
  rollback)
    SQL_SET="block_status = 'rolled_back', rollback_notes = coalesce(rollback_notes,'') || E'\n[rollback] $NOTE'"
    ;;
  *)
    echo "Invalid action"
    exit 1
    ;;
esac

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_blocklist_requests
set
  $SQL_SET,
  updated_at = now()
where id = '$BLOCK_ID';

select *
from soc_blocklist_requests
where id = '$BLOCK_ID';
SQL
