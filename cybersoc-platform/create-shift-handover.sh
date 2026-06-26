#!/usr/bin/env bash
set -e

SHIFT_NAME="${1:-Day Shift}"
OUTGOING="${2:-SOC Analyst Outgoing}"
INCOMING="${3:-SOC Analyst Incoming}"

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into soc_shift_handover (
  id,
  shift_date,
  shift_name,
  outgoing_analyst,
  incoming_analyst,
  open_incidents,
  p1_incidents,
  p2_incidents,
  critical_alerts,
  high_alerts,
  key_observations,
  pending_actions,
  risks,
  handover_status
)
values (
  'HANDOVER-' || to_char(now(), 'YYYYMMDD-HH24MISS'),
  current_date,
  '$SHIFT_NAME',
  '$OUTGOING',
  '$INCOMING',
  (select count(*) from incidents where status = 'open'),
  (select count(*) from incidents where priority = 'P1' and status = 'open'),
  (select count(*) from incidents where priority = 'P2' and status = 'open'),
  (select count(*) from alerts where severity = 'critical' and status = 'open'),
  (select count(*) from alerts where severity = 'high' and status = 'open'),
  'Review open incidents, P1/P2 queue, active detections, and source health.',
  'Continue triage of open SLA-risk incidents and validate FortiAnalyzer/WAF/EDR log flow.',
  'High event volume may affect dashboard performance; use Grafana dashboards for operational view.',
  'draft'
);

select *
from soc_shift_handover
order by created_at desc
limit 1;
SQL
