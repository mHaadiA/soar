#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

RUN_ID="PARSER-REG-$(date +%Y%m%d-%H%M%S)"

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
echo "CyberSOC Parser Regression Check"
echo "Run ID: $RUN_ID"
echo "============================================================"

run_psql <<SQL
insert into soc_parser_regression_runs (
  id,
  run_started_at,
  run_status,
  notes,
  created_at,
  updated_at
)
values (
  '$RUN_ID',
  now(),
  'running',
  'Day 25 parser regression check started.',
  now(),
  now()
);

delete from threat_events
where id in ('DAY25-PARSER-FORTINET','DAY25-PARSER-WAF');

insert into threat_events (
  id,
  external_id,
  timestamp,
  severity,
  type,
  source,
  destination,
  description,
  status,
  indicators,
  destination_port,
  raw_data,
  created_at,
  updated_at
)
values
(
  'DAY25-PARSER-FORTINET',
  'DAY25-PARSER-FORTINET',
  now(),
  'medium',
  'FORTINET Event',
  '10.255.25.1',
  '10.50.35.186',
  'DAY25-PARSER-TEST logver=704112878 devname="DAY25-FORTIGATE" devid="FGDAY25" type="traffic" subtype="forward" level="notice" srcip=10.255.25.1 srcport=44444 dstip=10.50.35.186 dstport=443 action=deny policyid=2501 service="HTTPS" srcintf="wan1" dstintf="lan" app="HTTPS" appcat="Web.Client" msg="parser regression fortinet test"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
),
(
  'DAY25-PARSER-WAF',
  'DAY25-PARSER-WAF',
  now(),
  'high',
  'WAF Event',
  '10.255.25.2',
  '10.50.29.222',
  'DAY25-PARSER-TEST waf event client_ip=10.255.25.2 server_ip=10.50.29.222 method=GET url="/login?id=1 union select password" action=blocked ruleid=DAY25-WAF-SQLI attack="SQL injection"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
);
SQL

./enrich-fortinet-events.sh >/tmp/day25-fortinet-parser.log 2>&1 || true
./enrich-waf-events.sh >/tmp/day25-waf-parser.log 2>&1 || true
./normalize-source-types.sh >/tmp/day25-normalize.log 2>&1 || true

run_psql <<SQL
insert into soc_parser_regression_results (
  id,
  run_id,
  test_name,
  source_type,
  parser_name,
  expected_fields,
  missing_fields,
  parser_quality,
  result_status,
  result_summary,
  created_at
)
select
  '$RUN_ID-FORTINET',
  '$RUN_ID',
  'Fortinet parser required fields',
  'firewall',
  parser_name,
  '["vendor","product","src_ip","dst_ip","event_action","device_name","parsed_fields"]'::jsonb,
  (
    select jsonb_agg(field_name)
    from (
      values
      ('vendor', vendor is null),
      ('product', product is null),
      ('src_ip', src_ip is null),
      ('dst_ip', dst_ip is null),
      ('event_action', event_action is null),
      ('device_name', device_name is null),
      ('parsed_fields', parsed_fields is null or parsed_fields = '{}'::jsonb)
    ) as f(field_name, missing)
    where missing
  ),
  parser_quality,
  case
    when vendor is not null
     and product is not null
     and src_ip is not null
     and dst_ip is not null
     and event_action is not null
     and parser_name is not null
    then 'pass'
    else 'fail'
  end,
  'Fortinet parser regression executed.',
  now()
from threat_events
where id = 'DAY25-PARSER-FORTINET'
on conflict (id) do nothing;

insert into soc_parser_regression_results (
  id,
  run_id,
  test_name,
  source_type,
  parser_name,
  expected_fields,
  missing_fields,
  parser_quality,
  result_status,
  result_summary,
  created_at
)
select
  '$RUN_ID-WAF',
  '$RUN_ID',
  'WAF parser required fields',
  'waf',
  parser_name,
  '["src_ip","dst_ip","event_action","url","http_method","waf_rule_id","parsed_fields"]'::jsonb,
  (
    select jsonb_agg(field_name)
    from (
      values
      ('src_ip', src_ip is null),
      ('dst_ip', dst_ip is null),
      ('event_action', event_action is null),
      ('url', url is null),
      ('http_method', http_method is null),
      ('waf_rule_id', waf_rule_id is null),
      ('parsed_fields', parsed_fields is null or parsed_fields = '{}'::jsonb)
    ) as f(field_name, missing)
    where missing
  ),
  parser_quality,
  case
    when src_ip is not null
     and dst_ip is not null
     and event_action is not null
     and parser_name is not null
    then 'pass'
    else 'fail'
  end,
  'WAF parser regression executed.',
  now()
from threat_events
where id = 'DAY25-PARSER-WAF'
on conflict (id) do nothing;

update soc_parser_regression_runs
set
  run_completed_at = now(),
  total_tests = (select count(*) from soc_parser_regression_results where run_id = '$RUN_ID'),
  passed_tests = (select count(*) from soc_parser_regression_results where run_id = '$RUN_ID' and result_status = 'pass'),
  failed_tests = (select count(*) from soc_parser_regression_results where run_id = '$RUN_ID' and result_status = 'fail'),
  warning_tests = (select count(*) from soc_parser_regression_results where run_id = '$RUN_ID' and result_status = 'warning'),
  run_status = case
    when exists (select 1 from soc_parser_regression_results where run_id = '$RUN_ID' and result_status = 'fail')
    then 'completed_with_failures'
    else 'completed'
  end,
  updated_at = now()
where id = '$RUN_ID';

delete from threat_events
where id in ('DAY25-PARSER-FORTINET','DAY25-PARSER-WAF');

select id, run_status, total_tests, passed_tests, failed_tests, warning_tests, run_started_at, run_completed_at
from soc_parser_regression_runs
where id = '$RUN_ID';

select test_name, source_type, parser_name, parser_quality, result_status, missing_fields
from soc_parser_regression_results
where run_id = '$RUN_ID'
order by test_name;
SQL

echo "Parser regression completed: $RUN_ID"
