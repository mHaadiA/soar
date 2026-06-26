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
-- Match IP IOCs
insert into soc_ioc_matches (
  id, ioc_id, event_id, matched_field, matched_value, match_context,
  severity, confidence, status, matched_at, created_at, updated_at
)
select
  'MATCH-' || md5(i.id || ':' || e.id || ':ip'),
  i.id,
  e.id,
  case
    when e.src_ip = i.indicator_value then 'src_ip'
    when e.dst_ip = i.indicator_value then 'dst_ip'
    when e.source = i.indicator_value then 'source'
    when e.destination = i.indicator_value then 'destination'
    else 'description'
  end,
  i.indicator_value,
  left(e.description, 1000),
  i.severity,
  i.confidence,
  'new',
  e.timestamp,
  now(),
  now()
from soc_threat_iocs i
join threat_events e
  on (
    e.src_ip = i.indicator_value
    or e.dst_ip = i.indicator_value
    or e.source = i.indicator_value
    or e.destination = i.indicator_value
    or e.description like '%' || i.indicator_value || '%'
  )
where i.status in ('active','observed')
  and i.indicator_type = 'ip'
  and e.timestamp > now() - interval '24 hours'
on conflict (id) do nothing;

-- Match domain IOCs
insert into soc_ioc_matches (
  id, ioc_id, event_id, matched_field, matched_value, match_context,
  severity, confidence, status, matched_at, created_at, updated_at
)
select
  'MATCH-' || md5(i.id || ':' || e.id || ':domain'),
  i.id,
  e.id,
  'description',
  i.indicator_value,
  left(e.description, 1000),
  i.severity,
  i.confidence,
  'new',
  e.timestamp,
  now(),
  now()
from soc_threat_iocs i
join threat_events e
  on lower(e.description) like '%' || lower(i.indicator_value) || '%'
where i.status in ('active','observed')
  and i.indicator_type = 'domain'
  and e.timestamp > now() - interval '24 hours'
on conflict (id) do nothing;

-- Match URL IOCs
insert into soc_ioc_matches (
  id, ioc_id, event_id, matched_field, matched_value, match_context,
  severity, confidence, status, matched_at, created_at, updated_at
)
select
  'MATCH-' || md5(i.id || ':' || e.id || ':url'),
  i.id,
  e.id,
  case when e.url = i.indicator_value then 'url' else 'description' end,
  i.indicator_value,
  left(e.description, 1000),
  i.severity,
  i.confidence,
  'new',
  e.timestamp,
  now(),
  now()
from soc_threat_iocs i
join threat_events e
  on (
    e.url = i.indicator_value
    or lower(e.description) like '%' || lower(i.indicator_value) || '%'
  )
where i.status in ('active','observed')
  and i.indicator_type = 'url'
  and e.timestamp > now() - interval '24 hours'
on conflict (id) do nothing;

update soc_threat_iocs i
set
  last_seen = x.last_seen,
  updated_at = now()
from (
  select ioc_id, max(matched_at) as last_seen
  from soc_ioc_matches
  group by ioc_id
) x
where i.id = x.ioc_id;

select
  i.indicator_type,
  i.indicator_value,
  i.severity,
  i.confidence,
  count(m.id) as matches
from soc_threat_iocs i
left join soc_ioc_matches m on m.ioc_id = i.id
group by i.indicator_type, i.indicator_value, i.severity, i.confidence
order by matches desc, i.confidence desc
limit 30;
SQL
