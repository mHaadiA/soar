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
  vendor = coalesce(vendor, 'microsoft'),
  product = case
    when lower(description) like '%powershell%' then 'Windows PowerShell'
    when lower(description) like '%active directory%' or lower(description) like '%domain controller%' then 'Active Directory'
    when lower(description) like '%security%' or lower(description) like '%eventid%' then 'Windows Security'
    else coalesce(product, 'Windows')
  end,

  windows_event_id = coalesce(
    windows_event_id,
    safe_int(extract_log_kv(description, 'EventID')),
    safe_int(extract_log_kv(description, 'eventid')),
    safe_int(extract_log_kv(description, 'event_id')),
    safe_int(extract_regex_value(description, 'EventID[=:\s]+"?([0-9]+)"?')),
    safe_int(extract_regex_value(description, 'event_id[=:\s]+"?([0-9]+)"?')),
    safe_int(extract_regex_value(description, '"EventID"[=:]"?([0-9]+)"?'))
  ),

  windows_channel = coalesce(
    windows_channel,
    extract_log_kv(description, 'Channel'),
    extract_log_kv(description, 'channel'),
    extract_regex_value(description, 'Channel[=:\s]+"?([^"\s,]+)"?')
  ),

  computer_name = coalesce(
    computer_name,
    extract_log_kv(description, 'Computer'),
    extract_log_kv(description, 'ComputerName'),
    extract_log_kv(description, 'hostname'),
    extract_log_kv(description, 'host'),
    extract_regex_value(description, 'Computer(Name)?[=:\s]+"?([^"\s,]+)"?')
  ),

  account_name = coalesce(
    account_name,
    extract_log_kv(description, 'TargetUserName'),
    extract_log_kv(description, 'AccountName'),
    extract_log_kv(description, 'SubjectUserName'),
    extract_log_kv(description, 'user'),
    "user"
  ),

  account_domain = coalesce(
    account_domain,
    extract_log_kv(description, 'TargetDomainName'),
    extract_log_kv(description, 'AccountDomain'),
    extract_log_kv(description, 'SubjectDomainName')
  ),

  target_user = coalesce(
    target_user,
    extract_log_kv(description, 'TargetUserName'),
    extract_log_kv(description, 'NewTargetUserName'),
    extract_log_kv(description, 'MemberName')
  ),

  target_domain = coalesce(
    target_domain,
    extract_log_kv(description, 'TargetDomainName')
  ),

  src_ip = coalesce(
    src_ip,
    extract_log_kv(description, 'IpAddress'),
    extract_log_kv(description, 'SourceNetworkAddress'),
    extract_log_kv(description, 'srcip'),
    source
  ),

  workstation_name = coalesce(
    workstation_name,
    extract_log_kv(description, 'WorkstationName'),
    extract_log_kv(description, 'Workstation')
  ),

  logon_type = coalesce(
    logon_type,
    extract_log_kv(description, 'LogonType')
  ),

  logon_process = coalesce(
    logon_process,
    extract_log_kv(description, 'LogonProcessName')
  ),

  authentication_package = coalesce(
    authentication_package,
    extract_log_kv(description, 'AuthenticationPackageName')
  ),

  failure_reason = coalesce(
    failure_reason,
    extract_log_kv(description, 'FailureReason'),
    extract_log_kv(description, 'Status'),
    extract_log_kv(description, 'SubStatus')
  ),

  process_name = coalesce(
    process_name,
    extract_log_kv(description, 'ProcessName'),
    extract_log_kv(description, 'NewProcessName'),
    extract_log_kv(description, 'Image')
  ),

  command_line = coalesce(
    command_line,
    extract_log_kv(description, 'CommandLine'),
    extract_log_kv(description, 'ScriptBlockText')
  ),

  parent_process_name = coalesce(
    parent_process_name,
    extract_log_kv(description, 'ParentProcessName'),
    extract_log_kv(description, 'ParentImage')
  ),

  group_name = coalesce(
    group_name,
    extract_log_kv(description, 'TargetGroupName'),
    extract_log_kv(description, 'GroupName')
  ),

  privilege_name = coalesce(
    privilege_name,
    extract_log_kv(description, 'PrivilegeList'),
    extract_log_kv(description, 'PrivilegeName')
  ),

  object_name = coalesce(
    object_name,
    extract_log_kv(description, 'ObjectName')
  ),

  normalized_source_type = case
    when source in (select ip_address from endpoint_inventory where endpoint_role = 'domain_controller')
      or lower(description) like '%domain controller%'
      or lower(description) like '%active directory%'
      then 'active_directory'
    when lower(description) like '%windows%'
      or lower(description) like '%eventid%'
      or lower(description) like '%powershell%'
      then 'windows'
    else coalesce(normalized_source_type, 'windows')
  end,

  parser_name = 'windows_ad_parser',
  parser_version = 'v1',

  normalized_type = case
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4625 then 'windows_failed_logon'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4624 then 'windows_success_logon'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4740 then 'ad_account_lockout'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4720 then 'ad_account_created'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4722 then 'ad_account_enabled'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) in (4728,4732,4756) then 'ad_privileged_group_change'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4771 then 'kerberos_preauth_failure'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4768 then 'kerberos_tgt_request'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4769 then 'kerberos_service_ticket'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4104 then 'powershell_scriptblock'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4688 then 'windows_process_creation'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 7045 then 'windows_service_installed'
    else coalesce(normalized_type, 'windows_event')
  end,

  normalized_severity = case
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) in (4728,4732,4756,7045) then 'high'
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) in (4625,4740,4771,4104,4688) then 'medium'
    else coalesce(normalized_severity, severity, 'low')
  end,

  identity_risk_score = case
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) in (4728,4732,4756) then 90
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 7045 then 85
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4104
      and lower(description) ~ '(downloadstring|invoke-webrequest|iex|encodedcommand|mimikatz|credential|bypass)' then 95
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4625 then 50
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) = 4740 then 65
    else coalesce(identity_risk_score, 20)
  end,

  parser_quality = case
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) is not null
     and coalesce(account_name, extract_log_kv(description, 'TargetUserName'), extract_log_kv(description, 'AccountName')) is not null
     and coalesce(computer_name, extract_log_kv(description, 'Computer'), extract_log_kv(description, 'ComputerName')) is not null then 95
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) is not null
     and coalesce(account_name, extract_log_kv(description, 'TargetUserName'), extract_log_kv(description, 'AccountName')) is not null then 85
    when coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))) is not null then 75
    else coalesce(parser_quality, 50)
  end,

  parsed_fields = coalesce(parsed_fields, '{}'::jsonb) || jsonb_strip_nulls(jsonb_build_object(
    'windows_event_id', coalesce(windows_event_id, safe_int(extract_log_kv(description, 'EventID'))),
    'channel', windows_channel,
    'computer_name', computer_name,
    'account_name', account_name,
    'account_domain', account_domain,
    'target_user', target_user,
    'src_ip', src_ip,
    'logon_type', logon_type,
    'authentication_package', authentication_package,
    'failure_reason', failure_reason,
    'process_name', process_name,
    'command_line', command_line,
    'group_name', group_name,
    'privilege_name', privilege_name
  )),

  updated_at = now()
where timestamp > now() - interval '24 hours'
  and (
    lower(description) like '%eventid%'
    or lower(description) like '%windows%'
    or lower(description) like '%powershell%'
    or lower(description) like '%security%'
    or lower(description) like '%kerberos%'
    or lower(description) like '%active directory%'
    or source in (select ip_address from endpoint_inventory where os_type = 'windows')
  );

select
  normalized_source_type,
  normalized_type,
  windows_event_id,
  parser_name,
  parser_quality,
  count(*) as events
from threat_events
where timestamp > now() - interval '24 hours'
  and normalized_source_type in ('windows','active_directory')
group by normalized_source_type, normalized_type, windows_event_id, parser_name, parser_quality
order by events desc;
SQL
