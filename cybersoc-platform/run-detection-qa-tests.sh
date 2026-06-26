#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

RUN_ID="DQA-RUN-$(date +%Y%m%d-%H%M%S)"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

run_psql() {
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

echo "============================================================"
echo "CyberSOC Detection QA Synthetic Test Runner"
echo "Run ID: $RUN_ID"
echo "============================================================"

echo
echo "=== 1. Register QA run and synthetic sources ==="

run_psql <<SQL
insert into soc_detection_test_runs (
  id,
  run_started_at,
  run_status,
  total_tests,
  notes
)
select
  '$RUN_ID',
  now(),
  'running',
  count(*),
  'Synthetic detection QA run started.'
from soc_detection_test_cases
where enabled = true;

insert into log_source_register (
  id,
  source_name,
  source_ip,
  source_type,
  owner_department,
  protocol,
  port,
  parser_status,
  onboarding_status,
  criticality,
  notes,
  created_at,
  updated_at
)
values
(
  'SRC-DAY24-FW',
  'DAY24 Synthetic Firewall QA Source',
  '10.255.24.1',
  'firewall',
  'Detection Engineering',
  'udp',
  5514,
  'active',
  'onboarded',
  'medium',
  'Synthetic source for Day 24 detection QA. Safe test only.',
  now(),
  now()
),
(
  'SRC-DAY24-SCAN',
  'DAY24 Synthetic Scan QA Source',
  '10.255.24.2',
  'syslog',
  'Detection Engineering',
  'udp',
  5514,
  'active',
  'onboarded',
  'medium',
  'Synthetic source for Day 24 detection QA. Safe test only.',
  now(),
  now()
),
(
  'SRC-DAY24-MALWARE',
  'DAY24 Synthetic Malware QA Source',
  '10.255.24.3',
  'syslog',
  'Detection Engineering',
  'udp',
  5514,
  'active',
  'onboarded',
  'medium',
  'Synthetic source for Day 24 detection QA. Safe test only.',
  now(),
  now()
),
(
  'SRC-DAY24-AUTH',
  'DAY24 Synthetic Auth QA Source',
  '10.255.24.5',
  'windows_ad',
  'Detection Engineering',
  'udp',
  5514,
  'active',
  'onboarded',
  'medium',
  'Synthetic source for Day 24 detection QA. Safe test only.',
  now(),
  now()
),
(
  'SRC-DAY24-WAF',
  'DAY24 Synthetic WAF QA Source',
  '10.255.24.6',
  'waf',
  'Detection Engineering',
  'udp',
  5514,
  'active',
  'onboarded',
  'medium',
  'Synthetic source for Day 24 detection QA. Safe test only.',
  now(),
  now()
)
on conflict (id) do update set
  source_name = excluded.source_name,
  source_ip = excluded.source_ip,
  source_type = excluded.source_type,
  parser_status = excluded.parser_status,
  onboarding_status = excluded.onboarding_status,
  updated_at = now();

select id, source_name, source_ip, source_type
from log_source_register
where id like 'SRC-DAY24-%'
order by id;
SQL

echo
echo "=== 2. Remove old Day 24 synthetic test data ==="

run_psql <<'SQL'
delete from alerts
where source like '10.255.24.%'
   or description ilike '%DAY24-SYNTHETIC%'
   or id like 'DAY24-%';

delete from threat_events
where id like 'DAY24-%'
   or external_id like 'DAY24-%'
   or source like '10.255.24.%';
SQL

echo
echo "=== 3. Insert synthetic test events ==="

run_psql <<SQL
-- DET-001 firewall deny burst
insert into threat_events (
  id, external_id, timestamp, severity, type, source, destination,
  description, status, indicators, destination_port, raw_data, created_at, updated_at
)
select
  'DAY24-DET001-' || gs::text,
  'DAY24-DET001-' || gs::text,
  now() - interval '30 seconds',
  'medium',
  'FORTINET Event',
  '10.255.24.1',
  '10.50.35.186',
  'DAY24-SYNTHETIC firewall denied blocked traffic logver=704112878 devname="DAY24-FW" type="traffic" srcip=10.255.24.1 dstip=10.50.35.186 action=deny service="HTTPS" policyid=2401 msg="synthetic firewall denied traffic"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
from generate_series(1, 12) gs;

-- DET-002 port scan
insert into threat_events (
  id, external_id, timestamp, severity, type, source, destination,
  description, status, indicators, destination_port, raw_data, created_at, updated_at
)
select
  'DAY24-DET002-' || gs::text,
  'DAY24-DET002-' || gs::text,
  now() - interval '25 seconds',
  'medium',
  'Network Event',
  '10.255.24.2',
  '10.50.35.186',
  'DAY24-SYNTHETIC scan port scan activity detected from synthetic source against multiple destination ports',
  'new',
  '[]'::jsonb,
  1000 + gs,
  '{}'::jsonb,
  now(),
  now()
from generate_series(1, 12) gs;

-- DET-003 malware / IOC
insert into threat_events (
  id, external_id, timestamp, severity, type, source, destination,
  description, status, indicators, destination_port, raw_data, created_at, updated_at
)
select
  'DAY24-DET003-' || gs::text,
  'DAY24-DET003-' || gs::text,
  now() - interval '20 seconds',
  'critical',
  'Malware Event',
  '10.255.24.3',
  '10.50.35.186',
  'DAY24-SYNTHETIC malware ioc hit detected suspicious executable hash match known malicious indicator',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
from generate_series(1, 3) gs;

-- DET-005 authentication failure burst
insert into threat_events (
  id, external_id, timestamp, severity, type, source, destination,
  description, status, indicators, destination_port, raw_data, created_at, updated_at
)
select
  'DAY24-DET005-' || gs::text,
  'DAY24-DET005-' || gs::text,
  now() - interval '15 seconds',
  'high',
  'Authentication Event',
  '10.255.24.5',
  '10.50.35.186',
  'DAY24-SYNTHETIC authentication failure failed login invalid password brute force attempt user=day24.test',
  'new',
  '[]'::jsonb,
  389,
  '{}'::jsonb,
  now(),
  now()
from generate_series(1, 10) gs;

-- WAF blocked attack
insert into threat_events (
  id, external_id, timestamp, severity, type, source, destination,
  description, status, indicators, destination_port, raw_data, created_at, updated_at
)
select
  'DAY24-WAF-' || gs::text,
  'DAY24-WAF-' || gs::text,
  now() - interval '10 seconds',
  'high',
  'WAF Event',
  '10.255.24.6',
  '10.50.29.222',
  'DAY24-SYNTHETIC waf event client_ip=10.255.24.6 server_ip=10.50.29.222 method=GET url="/login?id=1 union select password" action=blocked ruleid=DAY24-WAF-SQLI attack="SQL injection"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
from generate_series(1, 5) gs;

select source, count(*) as synthetic_events
from threat_events
where id like 'DAY24-%'
group by source
order by source;
SQL

echo
echo "=== 4. Run enrichment and alert promotion ==="

./enrich-events.sh >/tmp/day24-enrich.log 2>&1 || true
./enrich-fortinet-events.sh >/tmp/day24-fortinet-enrich.log 2>&1 || true
./enrich-waf-events.sh >/tmp/day24-waf-enrich.log 2>&1 || true
./promote-alerts.sh >/tmp/day24-promote-alerts.log 2>&1 || true
./promote-enriched-alerts-locked.sh >/tmp/day24-promote-enriched.log 2>&1 || true

echo
echo "=== 5. Record detection QA results ==="

run_psql <<SQL
insert into soc_detection_test_results (
  id,
  run_id,
  test_case_id,
  rule_id,
  expected_alert_title,
  expected_severity,
  synthetic_source_ip,
  expected_event_count,
  matched_alert_count,
  matched_alert_ids,
  result_status,
  result_summary,
  executed_at,
  created_at
)
select
  '$RUN_ID-' || t.id,
  '$RUN_ID',
  t.id,
  t.rule_id,
  t.expected_alert_title,
  t.expected_severity,
  t.synthetic_source_ip,
  t.event_count,
  coalesce(a.alert_count, 0),
  a.alert_ids,
  case
    when coalesce(a.alert_count, 0) > 0 then 'pass'
    when t.rule_id = 'DET-006' then 'warning'
    else 'fail'
  end,
  case
    when coalesce(a.alert_count, 0) > 0 then 'Expected alert observed for synthetic source.'
    when t.rule_id = 'DET-006' then 'No WAF alert observed. This may be acceptable if DET-006 is not implemented as active promotion logic yet.'
    else 'Expected alert was not observed. Detection rule or promotion script requires review.'
  end,
  now(),
  now()
from soc_detection_test_cases t
left join lateral (
  select
    count(*) as alert_count,
    string_agg(id, ', ' order by created_at desc) as alert_ids
  from alerts a
  where a.created_at > now() - interval '10 minutes'
    and (
      a.source = t.synthetic_source_ip
      or a.description ilike '%' || t.synthetic_source_ip || '%'
      or a.description ilike '%DAY24-SYNTHETIC%'
    )
    and (
      a.rule_id = t.rule_id
      or a.title ilike '%' || t.expected_alert_title || '%'
      or a.description ilike '%' || t.expected_alert_title || '%'
    )
) a on true
where t.enabled = true
on conflict (id) do nothing;

update soc_detection_test_runs
set
  run_completed_at = now(),
  run_status = case
    when exists (
      select 1 from soc_detection_test_results
      where run_id = '$RUN_ID'
        and result_status = 'fail'
    ) then 'completed_with_failures'
    else 'completed'
  end,
  total_tests = (select count(*) from soc_detection_test_results where run_id = '$RUN_ID'),
  passed_tests = (select count(*) from soc_detection_test_results where run_id = '$RUN_ID' and result_status = 'pass'),
  failed_tests = (select count(*) from soc_detection_test_results where run_id = '$RUN_ID' and result_status = 'fail'),
  warning_tests = (select count(*) from soc_detection_test_results where run_id = '$RUN_ID' and result_status = 'warning'),
  updated_at = now()
where id = '$RUN_ID';

select
  test_case_id,
  rule_id,
  expected_alert_title,
  synthetic_source_ip,
  matched_alert_count,
  result_status,
  result_summary
from soc_detection_test_results
where run_id = '$RUN_ID'
order by test_case_id;

select id, run_status, total_tests, passed_tests, failed_tests, warning_tests, run_started_at, run_completed_at
from soc_detection_test_runs
where id = '$RUN_ID';
SQL

echo
echo "=== 6. Clean synthetic operational events and alerts ==="

run_psql <<'SQL'
delete from alerts
where source like '10.255.24.%'
   or description ilike '%DAY24-SYNTHETIC%'
   or id like 'DAY24-%';

delete from threat_events
where id like 'DAY24-%'
   or external_id like 'DAY24-%'
   or source like '10.255.24.%';

select 'Synthetic Day 24 operational events and alerts cleaned. QA result records retained.' as cleanup_status;
SQL

echo
echo "Detection QA run completed: $RUN_ID"
