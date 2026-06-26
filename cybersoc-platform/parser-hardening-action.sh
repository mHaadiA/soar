#!/usr/bin/env bash
set -e

FINDING_ID="$1"
ACTION="$2"
ACTOR="${3:-Detection Engineering}"
NOTE="${4:-Updated by parser-hardening-action.sh}"

if [ -z "$FINDING_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./parser-hardening-action.sh FINDING-ID close|accept|reopen actor note"
  exit 1
fi

case "$ACTION" in
  close) STATUS="closed" ;;
  accept) STATUS="accepted" ;;
  reopen) STATUS="open" ;;
  *)
    echo "Invalid action. Use close, accept, or reopen."
    exit 1
    ;;
esac

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_FINDING_ID=$(sql_escape "$FINDING_ID")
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
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_parser_hardening_findings
set
  finding_status = '$STATUS',
  evidence = coalesce(evidence,'') || E'\n[$ACTION by $SAFE_ACTOR] $SAFE_NOTE',
  updated_at = now()
where id = '$SAFE_FINDING_ID';

select
  id,
  finding_area,
  finding_title,
  severity,
  finding_status,
  evidence
from soc_parser_hardening_findings
where id = '$SAFE_FINDING_ID';
SQL
