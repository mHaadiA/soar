#!/usr/bin/env bash
set -e

EXCEPTION_ID="$1"
ACTION="$2"
ACTOR="${3:-Risk Owner}"
NOTE="${4:-Updated by exception-action.sh}"

if [ -z "$EXCEPTION_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./exception-action.sh EXCEPTION-ID approve|reject|close|extend actor note"
  exit 1
fi

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_EXCEPTION_ID=$(sql_escape "$EXCEPTION_ID")
SAFE_ACTOR=$(sql_escape "$ACTOR")
SAFE_NOTE=$(sql_escape "$NOTE")

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  approve)
    SQL_SET="approval_status = 'approved', approver_name = '$SAFE_ACTOR', evidence = coalesce(evidence,'') || E'\n[approved] $SAFE_NOTE'"
    ;;
  reject)
    SQL_SET="approval_status = 'rejected', approver_name = '$SAFE_ACTOR', evidence = coalesce(evidence,'') || E'\n[rejected] $SAFE_NOTE'"
    ;;
  close)
    SQL_SET="review_status = 'closed', evidence = coalesce(evidence,'') || E'\n[closed] $SAFE_NOTE'"
    ;;
  extend)
    SQL_SET="expiry_date = current_date + 30, evidence = coalesce(evidence,'') || E'\n[extended 30 days by $SAFE_ACTOR] $SAFE_NOTE'"
    ;;
  *)
    echo "Invalid action. Use approve, reject, close, or extend."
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
update soc_exception_register
set
  $SQL_SET,
  updated_at = now()
where id = '$SAFE_EXCEPTION_ID';

select
  id,
  exception_area,
  exception_title,
  risk_level,
  approval_status,
  approver_name,
  expiry_date,
  review_status,
  evidence
from soc_exception_register
where id = '$SAFE_EXCEPTION_ID';
SQL
