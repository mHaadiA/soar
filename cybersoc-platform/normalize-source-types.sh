#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Source Type and Vendor Normalization"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Normalize using registered log source metadata.
update threat_events te
set
  normalized_source_type = case
    when l.source_type in ('fortianalyzer','firewall') then 'firewall'
    when l.source_type = 'waf' then 'waf'
    when l.source_type in ('windows_ad','active_directory') then 'active_directory'
    when l.source_type in ('linux','linux_endpoint') then 'linux'
    else coalesce(te.normalized_source_type, l.source_type)
  end,
  vendor = coalesce(
    te.vendor,
    case
      when l.source_type in ('fortianalyzer','firewall') then 'fortinet'
      when l.source_type = 'waf' then 'generic'
      else null
    end
  ),
  product = coalesce(
    te.product,
    case
      when l.source_type in ('fortianalyzer','firewall') then 'fortigate'
      when l.source_type = 'waf' then 'waf'
      else null
    end
  ),
  updated_at = now()
from log_source_register l
where te.timestamp > now() - interval '30 days'
  and (
    te.source = l.source_ip
    or te.src_ip = l.source_ip
    or te.dst_ip = l.source_ip
    or te.destination = l.source_ip
  );

-- Normalize remaining events using description patterns.
update threat_events
set
  normalized_source_type = 'firewall',
  vendor = coalesce(vendor, 'fortinet'),
  product = coalesce(product, 'fortigate'),
  updated_at = now()
where timestamp > now() - interval '30 days'
  and coalesce(normalized_source_type,'') = ''
  and lower(description) ~ 'devname=|devid=|logver=|fortigate|fortianalyzer';

update threat_events
set
  normalized_source_type = 'waf',
  vendor = coalesce(vendor, 'generic'),
  product = coalesce(product, 'waf'),
  updated_at = now()
where timestamp > now() - interval '30 days'
  and coalesce(normalized_source_type,'') = ''
  and lower(description) ~ 'waf|ruleid=|sql injection|xss|traversal';

update threat_events
set
  normalized_source_type = 'active_directory',
  vendor = coalesce(vendor, 'microsoft'),
  product = coalesce(product, 'windows'),
  updated_at = now()
where timestamp > now() - interval '30 days'
  and coalesce(normalized_source_type,'') = ''
  and lower(description) ~ 'windows|kerberos|failed login|logon|account|powershell';

update threat_events
set
  normalized_source_type = 'linux',
  vendor = coalesce(vendor, 'linux'),
  product = coalesce(product, 'linux'),
  updated_at = now()
where timestamp > now() - interval '30 days'
  and coalesce(normalized_source_type,'') = ''
  and lower(description) ~ 'sshd|sudo|pam|auditd|authentication failure';

-- Normalize common event types.
update threat_events
set
  normalized_type = case
    when normalized_type is not null and normalized_type <> '' then normalized_type
    when normalized_source_type = 'firewall' then 'firewall_event'
    when normalized_source_type = 'waf' then 'waf_event'
    when normalized_source_type = 'active_directory' then 'identity_event'
    when normalized_source_type = 'linux' then 'endpoint_event'
    else normalized_type
  end,
  updated_at = now()
where timestamp > now() - interval '30 days';

select
  normalized_source_type,
  vendor,
  product,
  count(*) as events,
  count(*) filter (where parser_name is not null) as parsed_events,
  round(avg(parser_quality)::numeric, 2) as avg_parser_quality
from threat_events
where timestamp > now() - interval '24 hours'
group by normalized_source_type, vendor, product
order by events desc;
SQL

echo "Source normalization completed."
