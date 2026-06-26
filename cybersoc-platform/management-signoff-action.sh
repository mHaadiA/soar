#!/usr/bin/env bash
set -e

SIGNOFF_ID="$1"
ACTION="$2"
ACTOR="${3:-Approver}"
NOTE="${4:-Updated by management-signoff-action.sh}"

if [ -z "$SIGNOFF_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./management-signoff-action.sh SIGNOFF-ID signoff|pending|reject actor note"
  exit 1
fi

case "$ACTION" in
  signoff) STATUS="signed_off" ;;
  pending) STATUS="pending" ;;
  reject) STATUS="rejected" ;;
  *)
    echo "Invalid action. Use signoff, pending, or reject."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_SIGNOFF_ID=$(sql_escape "$SIGNOFF_ID")
SAFE_ACTOR=$(sql_escape "$ACTOR")
SAFE_NOTE=$(sql_escape "$NOTE")

cd /home/sajjad/cybersoc-platform

if [ "$ACTION" = "signoff" ]; then
  EXTRA_SQL="signed_off_by = '$SAFE_ACTOR', signed_off_at = now(),"
else
  EXTRA_SQL="signed_off_by = null, signed_off_at = null,"
fi

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_management_signoffs
set
  signoff_status = '$STATUS',
  $EXTRA_SQL
  evidence_summary = coalesce(evidence_summary,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_SIGNOFF_ID';

select id, signoff_area, signoff_item, signoff_status, signed_off_by, signed_off_at, evidence_summary
from soc_management_signoffs
where id = '$SAFE_SIGNOFF_ID';
SQL
