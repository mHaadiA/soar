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
-- DET-006 Fortinet deny burst
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-006-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'Fortinet Deny Burst by Source',
  'medium',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    count(*)::text || ' Fortinet deny/block event(s)' ||
    ' | src=' || coalesce(src_ip, source, 'unknown') ||
    ' | dst=' || coalesce(max(dst_ip), 'unknown') ||
    ' | device=' || coalesce(max(device_name), 'unknown') ||
    ' | service=' || coalesce(max(service_name), 'unknown') ||
    ' | latest=' || max(description),
    2000
  ),
  'DET-006',
  'Command and Control',
  'T1071',
  75,
  md5('DET-006-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and vendor = 'fortinet'
  and (
    normalized_type = 'firewall_deny'
    or lower(coalesce(event_action,'')) in ('deny','denied','block','blocked')
  )
group by coalesce(src_ip, source, 'unknown'), date_trunc('minute', timestamp)
having count(*) >= 50
on conflict (id) do nothing;

-- DET-007 WAF SQL injection
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-007-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'WAF SQL Injection Attempt',
  'critical',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    count(*)::text || ' WAF SQL injection event(s)' ||
    ' | src=' || coalesce(src_ip, source, 'unknown') ||
    ' | dst=' || coalesce(max(dst_ip), 'unknown') ||
    ' | url=' || coalesce(max(url), 'unknown') ||
    ' | rule=' || coalesce(max(waf_rule_id), 'unknown') ||
    ' | latest=' || max(description),
    2000
  ),
  'DET-007',
  'Initial Access',
  'T1190',
  90,
  md5('DET-007-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'waf_sql_injection'
group by coalesce(src_ip, source, 'unknown'), date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-008 WAF XSS
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-008-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'WAF XSS Attempt',
  'high',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    count(*)::text || ' WAF XSS event(s)' ||
    ' | src=' || coalesce(src_ip, source, 'unknown') ||
    ' | dst=' || coalesce(max(dst_ip), 'unknown') ||
    ' | url=' || coalesce(max(url), 'unknown') ||
    ' | rule=' || coalesce(max(waf_rule_id), 'unknown') ||
    ' | latest=' || max(description),
    2000
  ),
  'DET-008',
  'Initial Access',
  'T1190',
  85,
  md5('DET-008-' || coalesce(src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'waf_xss'
group by coalesce(src_ip, source, 'unknown'), date_trunc('minute', timestamp)
on conflict (id) do nothing;

select rule_id, title, severity, count(*) as alerts
from alerts
where created_at > now() - interval '24 hours'
group by rule_id, title, severity
order by alerts desc;
SQL
