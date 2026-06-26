#!/usr/bin/env bash
set -e

REPORT_ID="$1"
ACTION="$2"
ACTOR="${3:-CIO Office}"
NOTE="${4:-Updated by executive-report-action.sh}"

if [ -z "$REPORT_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./executive-report-action.sh REPORT-ID review|approve|draft actor note"
  exit 1
fi

case "$ACTION" in
  review)
    STATUS="reviewed"
    EXTRA_SQL="reviewed_by = '$ACTOR', reviewed_at = now(),"
    ;;
  approve)
    STATUS="approved"
    EXTRA_SQL="approved_by = '$ACTOR', approved_at = now(),"
    ;;
  draft)
    STATUS="draft"
    EXTRA_SQL=""
    ;;
  *)
    echo "Invalid action. Use review, approve, or draft."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_REPORT_ID=$(sql_escape "$REPORT_ID")
SAFE_ACTOR=$(sql_escape "$ACTOR")
SAFE_NOTE=$(sql_escape "$NOTE")

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
update soc_executive_report_register
set
  report_status = '$STATUS',
  $EXTRA_SQL
  notes = coalesce(notes,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_REPORT_ID';

select
  id,
  report_title,
  report_status,
  report_file,
  reviewed_by,
  reviewed_at,
  approved_by,
  approved_at,
  notes
from soc_executive_report_register
where id = '$SAFE_REPORT_ID';
SQL
