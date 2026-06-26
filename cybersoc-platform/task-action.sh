#!/usr/bin/env bash
set -e

TASK_ID="$1"
ACTION="$2"
NOTE="${3:-No note}"

if [ -z "$TASK_ID" ] || [ -z "$ACTION" ]; then
  echo "Usage: ./task-action.sh TASK_ID start|done|close|cancel note"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

case "$ACTION" in
  start) STATUS="in_progress" ;;
  done) STATUS="done" ;;
  close) STATUS="closed" ;;
  cancel) STATUS="cancelled" ;;
  *) echo "Invalid action"; exit 1 ;;
esac

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_analyst_tasks
set
  status = '$STATUS',
  notes = coalesce(notes, '') || E'\n[$ACTION] ' || '$NOTE',
  updated_at = now()
where id = '$TASK_ID';

select id, title, priority, assigned_to, status, due_at, notes
from soc_analyst_tasks
where id = '$TASK_ID';
SQL
