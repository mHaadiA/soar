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
-- DET-011 Failed logon burst
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-011-' || coalesce(account_name, src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'AD Failed Logon Burst',
  'high',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    count(*)::text || ' failed logon event(s)' ||
    ' | account=' || coalesce(account_name, 'unknown') ||
    ' | src=' || coalesce(src_ip, source, 'unknown') ||
    ' | computer=' || coalesce(max(computer_name), 'unknown') ||
    ' | reason=' || coalesce(max(failure_reason), 'unknown'),
    2000
  ),
  'DET-011',
  'Credential Access',
  'T1110',
  85,
  md5('DET-011-' || coalesce(account_name, src_ip, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'windows_failed_logon'
group by coalesce(account_name, src_ip, source, 'unknown'), coalesce(src_ip, source, 'unknown'), account_name, date_trunc('minute', timestamp)
having count(*) >= 10
on conflict (id) do nothing;

-- DET-012 Account lockout
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-012-' || coalesce(target_user, account_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'AD Account Lockout',
  'medium',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    count(*)::text || ' account lockout event(s)' ||
    ' | account=' || coalesce(target_user, account_name, 'unknown') ||
    ' | computer=' || coalesce(max(computer_name), 'unknown'),
    2000
  ),
  'DET-012',
  'Credential Access',
  'T1110',
  75,
  md5('DET-012-' || coalesce(target_user, account_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'ad_account_lockout'
group by coalesce(target_user, account_name, source, 'unknown'), coalesce(src_ip, source, 'unknown'), target_user, account_name, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-013 Privileged group change
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-013-' || coalesce(target_user, account_name, group_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'Privileged Group Membership Change',
  'critical',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    'Privileged group membership changed' ||
    ' | account=' || coalesce(target_user, account_name, 'unknown') ||
    ' | group=' || coalesce(group_name, 'unknown') ||
    ' | actor=' || coalesce(account_name, 'unknown') ||
    ' | computer=' || coalesce(max(computer_name), 'unknown'),
    2000
  ),
  'DET-013',
  'Privilege Escalation',
  'T1098',
  95,
  md5('DET-013-' || coalesce(target_user, account_name, group_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'ad_privileged_group_change'
group by coalesce(target_user, account_name, group_name, source, 'unknown'), coalesce(src_ip, source, 'unknown'), target_user, account_name, group_name, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-014 Account created or enabled
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-014-' || coalesce(target_user, account_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'New or Enabled AD Account',
  'medium',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    'AD account created or enabled' ||
    ' | account=' || coalesce(target_user, account_name, 'unknown') ||
    ' | actor=' || coalesce(account_name, 'unknown') ||
    ' | event_id=' || coalesce(max(windows_event_id)::text, 'unknown'),
    2000
  ),
  'DET-014',
  'Persistence',
  'T1136',
  80,
  md5('DET-014-' || coalesce(target_user, account_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type in ('ad_account_created','ad_account_enabled')
group by coalesce(target_user, account_name, source, 'unknown'), coalesce(src_ip, source, 'unknown'), target_user, account_name, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-016 Suspicious PowerShell
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-016-' || coalesce(computer_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'Suspicious PowerShell Script Block',
  'critical',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    'Suspicious PowerShell detected' ||
    ' | user=' || coalesce(account_name, 'unknown') ||
    ' | computer=' || coalesce(computer_name, 'unknown') ||
    ' | command=' || coalesce(max(command_line), max(description)),
    2000
  ),
  'DET-016',
  'Execution',
  'T1059.001',
  90,
  md5('DET-016-' || coalesce(computer_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'powershell_scriptblock'
  and lower(coalesce(command_line, description)) ~ '(downloadstring|invoke-webrequest|iex|encodedcommand|mimikatz|credential|bypass|amsi)'
group by coalesce(computer_name, source, 'unknown'), coalesce(src_ip, source, 'unknown'), account_name, computer_name, date_trunc('minute', timestamp)
on conflict (id) do nothing;

-- DET-017 Service installation
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-017-' || coalesce(computer_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  'Suspicious Windows Service Installation',
  'high',
  'open',
  coalesce(src_ip, source, 'unknown'),
  max(timestamp),
  left(
    'Windows service installed' ||
    ' | computer=' || coalesce(computer_name, 'unknown') ||
    ' | process=' || coalesce(max(process_name), 'unknown') ||
    ' | actor=' || coalesce(account_name, 'unknown'),
    2000
  ),
  'DET-017',
  'Persistence',
  'T1543.003',
  85,
  md5('DET-017-' || coalesce(computer_name, source, 'unknown') || '-' || date_trunc('minute', timestamp)::text),
  count(*),
  min(timestamp),
  max(timestamp)
from threat_events
where timestamp > now() - interval '10 minutes'
  and normalized_type = 'windows_service_installed'
group by coalesce(computer_name, source, 'unknown'), coalesce(src_ip, source, 'unknown'), account_name, computer_name, date_trunc('minute', timestamp)
on conflict (id) do nothing;

select rule_id, title, severity, count(*) as alerts
from alerts
where created_at > now() - interval '24 hours'
  and rule_id between 'DET-011' and 'DET-018'
group by rule_id, title, severity
order by rule_id;
SQL
