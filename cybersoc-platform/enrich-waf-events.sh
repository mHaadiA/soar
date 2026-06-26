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
  vendor = coalesce(vendor, 'waf'),
  product = coalesce(product, 'Web Application Firewall'),
  normalized_source_type = 'waf',
  parser_name = 'waf_generic_parser',
  parser_version = 'v1',
  src_ip = coalesce(src_ip, extract_log_kv(description, 'srcip'), extract_log_kv(description, 'client_ip'), source),
  dst_ip = coalesce(dst_ip, extract_log_kv(description, 'dstip'), extract_log_kv(description, 'server_ip'), destination),
  event_action = coalesce(
    event_action,
    extract_log_kv(description, 'action'),
    case
      when lower(description) like '%block%' then 'blocked'
      when lower(description) like '%deny%' then 'denied'
      when lower(description) like '%allow%' then 'allowed'
      else null
    end
  ),
  url = coalesce(url, extract_log_kv(description, 'url'), extract_log_kv(description, 'uri'), extract_log_kv(description, 'request')),
  http_method = coalesce(http_method, extract_log_kv(description, 'method')),
  waf_rule_id = coalesce(waf_rule_id, extract_log_kv(description, 'ruleid'), extract_log_kv(description, 'rule_id'), extract_log_kv(description, 'signatureid')),
  normalized_type = case
    when lower(description) like '%sql injection%' or lower(description) like '%sqli%' then 'waf_sql_injection'
    when lower(description) like '%xss%' or lower(description) like '%cross site%' then 'waf_xss'
    when lower(description) like '%traversal%' or lower(description) like '%../%' then 'waf_path_traversal'
    when lower(description) like '%exploit%' then 'waf_exploit'
    when lower(description) like '%block%' or lower(description) like '%deny%' then 'waf_block'
    else coalesce(normalized_type, 'waf_event')
  end,
  normalized_severity = case
    when lower(description) like '%critical%' or lower(description) like '%exploit%' or lower(description) like '%sql injection%' then 'critical'
    when lower(description) like '%attack%' or lower(description) like '%xss%' or lower(description) like '%traversal%' then 'high'
    when lower(description) like '%blocked%' or lower(description) like '%denied%' then 'medium'
    else coalesce(normalized_severity, severity, 'medium')
  end,
  parser_quality = case
    when url is not null and event_action is not null and waf_rule_id is not null then 90
    when lower(description) like '%waf%' or source in (select source_ip from log_source_register where source_type = 'waf') then 80
    else 60
  end,
  parsed_fields = coalesce(parsed_fields, '{}'::jsonb) || jsonb_strip_nulls(jsonb_build_object(
    'client_ip', extract_log_kv(description, 'client_ip'),
    'srcip', extract_log_kv(description, 'srcip'),
    'server_ip', extract_log_kv(description, 'server_ip'),
    'dstip', extract_log_kv(description, 'dstip'),
    'url', extract_log_kv(description, 'url'),
    'uri', extract_log_kv(description, 'uri'),
    'method', extract_log_kv(description, 'method'),
    'rule_id', coalesce(extract_log_kv(description, 'ruleid'), extract_log_kv(description, 'rule_id'), extract_log_kv(description, 'signatureid')),
    'action', extract_log_kv(description, 'action')
  )),
  updated_at = now()
where
  timestamp > now() - interval '7 days'
  and (
    source in (select source_ip from log_source_register where source_type = 'waf')
    or lower(description) like '%waf%'
    or lower(description) like '%sql injection%'
    or lower(description) like '%xss%'
    or lower(description) like '%traversal%'
  );

select
  normalized_source_type,
  normalized_type,
  normalized_severity,
  parser_quality,
  count(*) as events
from threat_events
where timestamp > now() - interval '24 hours'
  and normalized_source_type = 'waf'
group by normalized_source_type, normalized_type, normalized_severity, parser_quality
order by events desc;
SQL
