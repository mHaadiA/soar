#!/usr/bin/env bash
set -e

ITEM_TYPE="$1"
ITEM_ID="$2"
ACTION="$3"
ACTOR="${4:-Compliance Manager}"
NOTE="${5:-Updated by compliance-action.sh}"

if [ -z "$ITEM_TYPE" ] || [ -z "$ITEM_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage:"
  echo "  ./compliance-action.sh gap GAP-ID close|accept|reopen actor note"
  echo "  ./compliance-action.sh report REPORT-ID review|approve|draft actor note"
  echo "  ./compliance-action.sh control CONTROL-ID implemented|partial|accepted actor note"
  exit 1
fi

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_ITEM_ID=$(sql_escape "$ITEM_ID")
SAFE_ACTOR=$(sql_escape "$ACTOR")
SAFE_NOTE=$(sql_escape "$NOTE")

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

case "$ITEM_TYPE" in
  gap)
    case "$ACTION" in
      close) STATUS="closed" ;;
      accept) STATUS="accepted" ;;
      reopen) STATUS="open" ;;
      *) echo "Invalid gap action."; exit 1 ;;
    esac

    $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_compliance_gaps
set
  gap_status = '$STATUS',
  evidence = coalesce(evidence,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_ITEM_ID';

select id, control_ref, gap_title, severity, gap_status, evidence
from soc_compliance_gaps
where id = '$SAFE_ITEM_ID';
SQL
    ;;

  report)
    case "$ACTION" in
      review)
        SQL_SET="report_status = 'reviewed', reviewed_by = '$SAFE_ACTOR', reviewed_at = now(), notes = coalesce(notes,'') || E'\n[reviewed] $SAFE_NOTE'"
        ;;
      approve)
        SQL_SET="report_status = 'approved', approved_by = '$SAFE_ACTOR', approved_at = now(), notes = coalesce(notes,'') || E'\n[approved] $SAFE_NOTE'"
        ;;
      draft)
        SQL_SET="report_status = 'draft', notes = coalesce(notes,'') || E'\n[draft] $SAFE_NOTE'"
        ;;
      *) echo "Invalid report action."; exit 1 ;;
    esac

    $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_regulator_reports
set
  $SQL_SET,
  updated_at = now()
where id = '$SAFE_ITEM_ID';

select id, report_title, report_status, reviewed_by, approved_by, report_file, notes
from soc_regulator_reports
where id = '$SAFE_ITEM_ID';
SQL
    ;;

  control)
    case "$ACTION" in
      implemented|partial|accepted) STATUS="$ACTION" ;;
      *) echo "Invalid control action."; exit 1 ;;
    esac

    $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_compliance_controls
set
  implementation_status = '$STATUS',
  updated_at = now()
where id = '$SAFE_ITEM_ID';

select id, control_id, control_title, implementation_status, responsible_team
from soc_compliance_controls
where id = '$SAFE_ITEM_ID';
SQL
    ;;

  *)
    echo "Invalid item type. Use gap, report, or control."
    exit 1
    ;;
esac
