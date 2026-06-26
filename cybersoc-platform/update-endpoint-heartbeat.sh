#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
update endpoint_inventory e
set
  last_seen = x.last_seen,
  agent_status = case
    when x.last_seen > now() - interval '30 minutes' then 'active'
    when x.last_seen is not null then 'stale'
    else e.agent_status
  end,
  onboarding_status = case
    when x.last_seen is not null then 'onboarded'
    else e.onboarding_status
  end,
  updated_at = now()
from (
  select
    endpoint_id,
    max(timestamp) as last_seen
  from (
    select e.id as endpoint_id, te.timestamp
    from endpoint_inventory e
    join threat_events te
      on (
        te.src_ip = e.ip_address
        or te.dst_ip = e.ip_address
        or te.source = e.ip_address
        or te.destination = e.ip_address
      )
  ) s
  group by endpoint_id
) x
where e.id = x.endpoint_id;

select id, hostname, ip_address, agent_status, onboarding_status, last_seen
from endpoint_inventory
order by hostname;
SQL
