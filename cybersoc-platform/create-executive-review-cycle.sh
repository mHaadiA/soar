#!/usr/bin/env bash
set -e

REVIEW_NAME="${1:-CyberSOC Monthly Executive Review}"

cd /home/sajjad/cybersoc-platform

CYCLE_ID="EXEC-REVIEW-$(date +%Y%m)"
PERIOD_START="$(date +%Y-%m-01)"
PERIOD_END="$(date +%F)"

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_REVIEW_NAME=$(sql_escape "$REVIEW_NAME")

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_executive_review_cycles (
  id,
  review_name,
  review_type,
  period_start,
  period_end,
  chair_role,
  prepared_by,
  review_status,
  summary,
  created_at,
  updated_at
)
values (
  '$CYCLE_ID',
  '$SAFE_REVIEW_NAME',
  'monthly',
  '$PERIOD_START',
  '$PERIOD_END',
  'CIO / CISO',
  'SOC Manager',
  'draft',
  'Monthly CyberSOC executive review cycle created.',
  now(),
  now()
)
on conflict (id) do update set
  review_name = excluded.review_name,
  period_start = excluded.period_start,
  period_end = excluded.period_end,
  updated_at = now();

select *
from soc_executive_review_cycles
where id = '$CYCLE_ID';
SQL
