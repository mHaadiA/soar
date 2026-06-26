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
update threat_events
set
  vendor = 'fortinet',
  product = case
    when lower(description) like '%fortianalyzer%' then 'FortiAnalyzer'
    when lower(description) like '%fortigate%' then 'FortiGate'
    when description like '%devname=%' and description like '%devid=%' then 'FortiGate'
    else coalesce(product, 'Fortinet')
  end,
  device_name = coalesce(device_name, extract_log_kv(description, 'devname')),
  device_id = coalesce(device_id, extract_log_kv(description, 'devid')),
  event_action = coalesce(
    event_action,
    extract_log_kv(description, 'action'),
    extract_log_kv(description, 'eventtype')
  ),
  policy_id = coalesce(policy_id, extract_log_kv(description, 'policyid')),
  service_name = coalesce(service_name, extract_log_kv(description, 'service')),
  src_ip = coalesce(src_ip, extract_log_kv(description, 'srcip'), source),
  dst_ip = coalesce(dst_ip, extract_log_kv(description, 'dstip'), destination),
  src_port = coalesce(src_port, nullif(extract_log_kv(description, 'srcport'), '')::integer),
  dst_port = coalesce(
    dst_port,
    destination_port,
    nullif(extract_log_kv(description, 'dstport'), '')::integer
  ),
  src_interface = coalesce(src_interface, extract_log_kv(description, 'srcintf')),
  dst_interface = coalesce(dst_interface, extract_log_kv(description, 'dstintf')),
  src_country = coalesce(src_country, extract_log_kv(description, 'srccountry')),
  dst_country = coalesce(dst_country, extract_log_kv(description, 'dstcountry')),
  application = coalesce(application, extract_log_kv(description, 'app')),
  application_category = coalesce(application_category, extract_log_kv(description, 'appcat')),
  url = coalesce(url, extract_log_kv(description, 'url')),
  http_method = coalesce(http_method, extract_log_kv(description, 'method')),
  normalized_source_type = 'firewall',
  parser_name = 'fortinet_kv_parser',
  parser_version = 'v2',
  parser_quality = case
    when extract_log_kv(description, 'srcip') is not null
     and extract_log_kv(description, 'dstip') is not null
     and extract_log_kv(description, 'action') is not null then 95
    when extract_log_kv(description, 'srcip') is not null
     and extract_log_kv(description, 'dstip') is not null then 85
    when description like '%devname=%' then 75
    else 60
  end,
  parsed_fields = jsonb_strip_nulls(jsonb_build_object(
    'devname', extract_log_kv(description, 'devname'),
    'devid', extract_log_kv(description, 'devid'),
    'logid', extract_log_kv(description, 'logid'),
    'type', extract_log_kv(description, 'type'),
    'subtype', extract_log_kv(description, 'subtype'),
    'level', extract_log_kv(description, 'level'),
    'srcip', extract_log_kv(description, 'srcip'),
    'srcport', extract_log_kv(description, 'srcport'),
    'dstip', extract_log_kv(description, 'dstip'),
    'dstport', extract_log_kv(description, 'dstport'),
    'action', extract_log_kv(description, 'action'),
    'policyid', extract_log_kv(description, 'policyid'),
    'service', extract_log_kv(description, 'service'),
    'srcintf', extract_log_kv(description, 'srcintf'),
    'dstintf', extract_log_kv(description, 'dstintf'),
    'app', extract_log_kv(description, 'app'),
    'appcat', extract_log_kv(description, 'appcat'),
    'url', extract_log_kv(description, 'url'),
    'msg', extract_log_kv(description, 'msg')
  )),
  normalized_type = case
    when lower(coalesce(extract_log_kv(description, 'action'), '')) in ('deny','denied','block','blocked') then 'firewall_deny'
    when lower(coalesce(extract_log_kv(description, 'action'), '')) in ('accept','allow','allowed') then 'firewall_allow'
    when lower(description) like '%scan%' then 'network_scan'
    when lower(description) like '%malware%' or lower(description) like '%virus%' then 'malware_ioc'
    when lower(description) like '%utm%' then 'utm_event'
    else coalesce(normalized_type, 'firewall_event')
  end,
  normalized_severity = case
    when lower(coalesce(extract_log_kv(description, 'level'), '')) in ('critical','alert','emergency') then 'critical'
    when lower(coalesce(extract_log_kv(description, 'level'), '')) in ('error','high') then 'high'
    when lower(coalesce(extract_log_kv(description, 'level'), '')) in ('warning','medium') then 'medium'
    when lower(coalesce(extract_log_kv(description, 'level'), '')) in ('notice','information','info','debug') then 'low'
    else coalesce(normalized_severity, severity, 'low')
  end,
  updated_at = now()
where
  timestamp > now() - interval '7 days'
  and (
    description like '%devname=%'
    or description like '%devid=%'
    or description like '%logver=%'
    or description like '%policyid=%'
  );

select
  vendor,
  product,
  normalized_source_type,
  parser_name,
  parser_quality,
  count(*) as events
from threat_events
where timestamp > now() - interval '24 hours'
group by vendor, product, normalized_source_type, parser_name, parser_quality
order by events desc;
SQL
