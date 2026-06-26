#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Normalize new events first
update threat_events
set
  normalized_severity =
    case
      when lower(coalesce(severity,'')) in ('critical','crit','emergency','alert') then 'critical'
      when lower(coalesce(severity,'')) in ('high','error','err') then 'high'
      when lower(coalesce(severity,'')) in ('medium','warning','warn') then 'medium'
      when lower(coalesce(severity,'')) in ('low','info','informational','notice','debug') then 'low'
      when lower(coalesce(description,'')) like '%denied%' then 'medium'
      when lower(coalesce(description,'')) like '%blocked%' then 'medium'
      when lower(coalesce(description,'')) like '%failed%' then 'medium'
      when lower(coalesce(description,'')) like '%attack%' then 'high'
      when lower(coalesce(description,'')) like '%malware%' then 'critical'
      when lower(coalesce(description,'')) like '%exploit%' then 'critical'
      else 'low'
    end,
  normalized_type =
    case
      when lower(coalesce(description,'')) like '%login%' or lower(coalesce(description,'')) like '%auth%' then 'authentication'
      when lower(coalesce(description,'')) like '%denied%' or lower(coalesce(description,'')) like '%blocked%' then 'network_denied'
      when lower(coalesce(description,'')) like '%scan%' then 'network_scan'
      when lower(coalesce(description,'')) like '%malware%' or lower(coalesce(description,'')) like '%ioc%' then 'malware_ioc'
      when lower(coalesce(description,'')) like '%waf%' or source in ('10.50.29.222','10.61.3.21') then 'waf_event'
      when source = '10.61.3.1' then 'firewall_event'
      else coalesce(type,'generic_event')
    end,
  parser_quality =
    case
      when source in ('10.61.3.1','10.50.29.222','10.61.3.21','10.50.30.202') then 80
      else 50
    end
where timestamp > now() - interval '30 minutes';

-- DET-001 Firewall denied traffic burst
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-001-' || source || '-' || date_trunc('minute', timestamp)::text),
  'Firewall Denied Traffic Burst',
  'medium',
  'open',
  source,
  max(timestamp),
  left(count(*)::text || ' firewall denied/blocked event(s). Latest: ' || max(description), 2000),
  'DET-001',
  'Command and Control',
  'T1071',
  70,
  md5('DET-001-' || source || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '30 minutes'
  and source = '10.61.3.1'
  and (
    lower(description) like '%denied%'
    or lower(description) like '%blocked%'
    or normalized_type = 'firewall_event'
  )
group by source, date_trunc('minute', timestamp)
having count(*) >= 10
on conflict (id) do nothing;

-- DET-002 Port scan activity
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-002-' || source || '-' || date_trunc('minute', timestamp)::text),
  'Port Scan Activity',
  'medium',
  'open',
  source,
  max(timestamp),
  left(count(*)::text || ' scan-like event(s). Latest: ' || max(description), 2000),
  'DET-002',
  'Discovery',
  'T1046',
  75,
  md5('DET-002-' || source || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '30 minutes'
  and (
    lower(description) like '%scan%'
    or lower(description) like '%port scan%'
    or normalized_type = 'network_scan'
  )
group by source, date_trunc('minute', timestamp)
having count(*) >= 5
on conflict (id) do nothing;

-- DET-003 Malware or IOC
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-003-' || source || '-' || date_trunc('minute', timestamp)::text),
  'Malware or IOC Hit',
  'critical',
  'open',
  source,
  max(timestamp),
  left(count(*)::text || ' malware/IOC/exploit event(s). Latest: ' || max(description), 2000),
  'DET-003',
  'Execution',
  'T1204',
  90,
  md5('DET-003-' || source || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '30 minutes'
  and (
    lower(description) like '%malware%'
    or lower(description) like '%ioc%'
    or lower(description) like '%exploit%'
    or lower(description) like '%malicious%'
    or normalized_type = 'malware_ioc'
  )
group by source, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-004 WAF attack/block
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-004-' || source || '-' || date_trunc('minute', timestamp)::text),
  'WAF Attack or Block Event',
  'high',
  'open',
  source,
  max(timestamp),
  left(count(*)::text || ' WAF attack/block event(s). Latest: ' || max(description), 2000),
  'DET-004',
  'Initial Access',
  'T1190',
  85,
  md5('DET-004-' || source || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '30 minutes'
  and source in ('10.50.29.222','10.61.3.21')
  and (
    lower(description) like '%attack%'
    or lower(description) like '%blocked%'
    or lower(description) like '%sql%'
    or lower(description) like '%xss%'
    or lower(description) like '%traversal%'
    or lower(description) like '%exploit%'
    or normalized_type = 'waf_event'
  )
group by source, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-005 Authentication failure burst
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-005-' || source || '-' || date_trunc('minute', timestamp)::text),
  'Authentication Failure Burst',
  'high',
  'open',
  source,
  max(timestamp),
  left(count(*)::text || ' authentication failure event(s). Latest: ' || max(description), 2000),
  'DET-005',
  'Credential Access',
  'T1110',
  80,
  md5('DET-005-' || source || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '30 minutes'
  and (
    lower(description) like '%failed login%'
    or lower(description) like '%login failed%'
    or lower(description) like '%authentication failure%'
    or lower(description) like '%invalid password%'
    or normalized_type = 'authentication'
  )
group by source, date_trunc('minute', timestamp)
having count(*) >= 10
on conflict (id) do nothing;

update integrations
set
  status = 'connected',
  events_received = (select count(*) from threat_events),
  health_score = 100,
  last_sync = now(),
  updated_at = now()
where id in (select id from integrations limit 1);

select count(*) as alerts_count from alerts;
select rule_id, title, severity, count(*) as total
from alerts
group by rule_id, title, severity
order by total desc;
SQL
