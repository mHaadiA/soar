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
update log_source_register l
set
  last_event_seen = x.last_seen,
  parser_status = case
    when x.parsed_events > 0 then 'active'
    when x.total_events > 0 then 'partial'
    else l.parser_status
  end,
  onboarding_status = case
    when x.total_events > 0 then 'onboarded'
    else l.onboarding_status
  end,
  updated_at = now()
from (
  select
    l.id,
    max(te.timestamp) as last_seen,
    count(te.id) as total_events,
    count(te.id) filter (where te.parser_name is not null) as parsed_events
  from log_source_register l
  left join threat_events te
    on te.source = l.source_ip
    or te.src_ip = l.source_ip
    or te.destination = l.source_ip
    or te.dst_ip = l.source_ip
  where te.timestamp > now() - interval '24 hours'
  group by l.id
) x
where l.id = x.id;

update integrations i
set
  last_sync = x.last_seen,
  events_received = greatest(coalesce(i.events_received, 0), x.total_events),
  status = case when x.total_events > 0 then 'connected' else i.status end,
  health_score = case when x.total_events > 0 then 100 else i.health_score end,
  updated_at = now()
from (
  select
    source,
    max(timestamp) as last_seen,
    count(*) as total_events
  from threat_events
  where timestamp > now() - interval '24 hours'
  group by source
) x
where i.config->>'source_ip' = x.source
   or i.id ilike '%' || replace(x.source, '.', '-') || '%';

select id, source_name, source_ip, source_type, parser_status, onboarding_status, last_event_seen
from log_source_register
order by criticality, source_name;
SQL
