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
-- IPs from normalized fields
insert into soc_threat_iocs (
  id, indicator_type, indicator_value, source_name, source_reference,
  tlp, confidence, severity, first_seen, last_seen, expiry_at, status, tags, raw_context
)
select
  'IOC-' || upper(md5('observed-ip:' || ip_value)),
  'ip',
  ip_value,
  'Observed in CyberSOC Events',
  'threat_events',
  'amber',
  40,
  'low',
  min(timestamp),
  max(timestamp),
  now() + interval '7 days',
  'observed',
  '["observed","auto-extracted"]'::jsonb,
  jsonb_build_object('event_count', count(*))
from (
  select timestamp, src_ip as ip_value from threat_events where timestamp > now() - interval '24 hours' and src_ip is not null
  union all
  select timestamp, dst_ip as ip_value from threat_events where timestamp > now() - interval '24 hours' and dst_ip is not null
  union all
  select timestamp, source as ip_value from threat_events where timestamp > now() - interval '24 hours' and source ~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'
  union all
  select timestamp, destination as ip_value from threat_events where timestamp > now() - interval '24 hours' and destination ~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'
) s
where ip_value is not null
  and ip_value !~ '^10\.'
  and ip_value !~ '^127\.'
  and ip_value !~ '^192\.168\.'
  and ip_value !~ '^172\.(1[6-9]|2[0-9]|3[0-1])\.'
group by ip_value
on conflict (indicator_type, indicator_value, source_name) do update set
  last_seen = excluded.last_seen,
  raw_context = excluded.raw_context,
  updated_at = now();

-- URLs from normalized url field
insert into soc_threat_iocs (
  id, indicator_type, indicator_value, source_name, source_reference,
  tlp, confidence, severity, first_seen, last_seen, expiry_at, status, tags, raw_context
)
select
  'IOC-' || upper(md5('observed-url:' || url)),
  'url',
  url,
  'Observed in CyberSOC Events',
  'threat_events.url',
  'amber',
  45,
  'medium',
  min(timestamp),
  max(timestamp),
  now() + interval '7 days',
  'observed',
  '["observed","url","auto-extracted"]'::jsonb,
  jsonb_build_object('event_count', count(*))
from threat_events
where timestamp > now() - interval '24 hours'
  and url is not null
  and length(url) > 4
group by url
on conflict (indicator_type, indicator_value, source_name) do update set
  last_seen = excluded.last_seen,
  raw_context = excluded.raw_context,
  updated_at = now();

select indicator_type, source_name, status, count(*) as iocs
from soc_threat_iocs
group by indicator_type, source_name, status
order by indicator_type, source_name, status;
SQL
