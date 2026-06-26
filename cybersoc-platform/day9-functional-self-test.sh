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

cleanup_day9_test_events() {
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL' >/dev/null 2>&1 || true
delete from alerts
where description like '%TEST-FORTIGATE%'
   or description like '%WAF-SQLI-001%'
   or source in ('203.0.113.10','198.51.100.25');

delete from threat_events
where id in ('TEST-DAY9-FORTINET-001','TEST-DAY9-WAF-001');
SQL
}

trap cleanup_day9_test_events EXIT

echo
echo "============================================================"
echo "Day 9 Functional Self-Test"
echo "============================================================"

echo
echo "Cleaning any previous temporary Day 9 test events..."
cleanup_day9_test_events

echo
echo "Inserting temporary Day 9 parser test events..."

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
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
  'TEST-DAY9-FORTINET-001',
  'TEST-DAY9-FORTINET-001',
  now(),
  'medium',
  'FORTINET Event',
  '203.0.113.10',
  '10.50.35.186',
  'logver=704112878 devname="TEST-FORTIGATE" devid="FGTEST123" type="traffic" subtype="forward" level="notice" srcip=203.0.113.10 srcport=44444 dstip=10.50.35.186 dstport=443 action=deny policyid=101 service="HTTPS" srcintf="wan1" dstintf="lan" app="HTTPS" appcat="Web.Client" msg="test denied traffic"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
),
(
  'TEST-DAY9-WAF-001',
  'TEST-DAY9-WAF-001',
  now(),
  'high',
  'WAF Event',
  '198.51.100.25',
  '10.50.29.222',
  'waf event client_ip=198.51.100.25 server_ip=10.50.29.222 method=GET url="/login?id=1 union select password" action=blocked ruleid=WAF-SQLI-001 attack="SQL injection"',
  'new',
  '[]'::jsonb,
  443,
  '{}'::jsonb,
  now(),
  now()
);

select id, timestamp, type, source, destination
from threat_events
where id in ('TEST-DAY9-FORTINET-001','TEST-DAY9-WAF-001')
order by id;
SQL

echo
echo "Running Day 9 enrichment scripts..."

if [ ! -x ./enrich-fortinet-events.sh ]; then
  echo "ERROR: enrich-fortinet-events.sh missing or not executable"
  exit 1
fi

if [ ! -x ./enrich-waf-events.sh ]; then
  echo "ERROR: enrich-waf-events.sh missing or not executable"
  exit 1
fi

./enrich-fortinet-events.sh
./enrich-waf-events.sh

echo
echo "Verifying enriched test events..."

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  id,
  vendor,
  product,
  normalized_source_type,
  parser_name,
  parser_quality,
  src_ip,
  dst_ip,
  event_action,
  device_name,
  service_name,
  url,
  waf_rule_id,
  normalized_type,
  normalized_severity,
  parsed_fields
from threat_events
where id in ('TEST-DAY9-FORTINET-001','TEST-DAY9-WAF-001')
order by id;

select
  case
    when count(*) filter (
      where id = 'TEST-DAY9-FORTINET-001'
        and vendor = 'fortinet'
        and src_ip = '203.0.113.10'
        and dst_ip = '10.50.35.186'
        and event_action is not null
        and parser_name is not null
    ) = 1
     and count(*) filter (
      where id = 'TEST-DAY9-WAF-001'
        and normalized_source_type = 'waf'
        and src_ip is not null
        and parser_name is not null
    ) = 1
    then 'PASS: Day 9 enrichment functional self-test passed'
    else 'FAIL: Day 9 enrichment functional self-test failed'
  end as day9_test_status
from threat_events
where id in ('TEST-DAY9-FORTINET-001','TEST-DAY9-WAF-001');
SQL

echo
echo "Cleaning up temporary test events..."
cleanup_day9_test_events

echo
echo "============================================================"
echo "DAY 9 FINAL SHORT SUMMARY - MISSING ITEMS"
echo "============================================================"

DAY9_MISSING_COUNT=0

echo
echo "=== Day 9 database objects missing ==="

DAY9_DB_MISSING=$($COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -At' <<'SQL'
with expected_views(table_name) as (
  values
  ('vw_parser_quality_summary'),
  ('vw_fortinet_event_summary'),
  ('vw_waf_event_summary'),
  ('vw_top_talkers_24h'),
  ('vw_top_targets_24h')
),
expected_columns(column_name) as (
  values
  ('vendor'),
  ('product'),
  ('device_name'),
  ('device_id'),
  ('event_action'),
  ('policy_id'),
  ('service_name'),
  ('src_ip'),
  ('dst_ip'),
  ('src_port'),
  ('dst_port'),
  ('src_interface'),
  ('dst_interface'),
  ('src_country'),
  ('dst_country'),
  ('url'),
  ('http_method'),
  ('waf_rule_id'),
  ('application'),
  ('application_category'),
  ('normalized_source_type'),
  ('parser_version'),
  ('parsed_fields'),
  ('parser_name'),
  ('parser_quality'),
  ('normalized_type'),
  ('normalized_severity')
)
select 'missing view: ' || e.table_name
from expected_views e
where not exists (
  select 1 from information_schema.views v
  where v.table_schema = 'public'
    and v.table_name = e.table_name
)
union all
select 'missing threat_events column: ' || e.column_name
from expected_columns e
where not exists (
  select 1 from information_schema.columns c
  where c.table_schema = 'public'
    and c.table_name = 'threat_events'
    and c.column_name = e.column_name
)
union all
select 'missing function: extract_log_kv'
where not exists (
  select 1 from pg_proc where proname = 'extract_log_kv'
)
order by 1;
SQL
)

if [ -z "$DAY9_DB_MISSING" ]; then
  echo "No missing Day 9 database objects found."
else
  echo "$DAY9_DB_MISSING"
  DAY9_MISSING_COUNT=$((DAY9_MISSING_COUNT + $(echo "$DAY9_DB_MISSING" | grep -c .)))
fi

echo
echo "=== Day 9 detection rules missing ==="

RULE_TABLE_EXISTS=$($COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -At' <<'SQL'
select case when to_regclass('public.detection_rule_registry') is null then 'no' else 'yes' end;
SQL
)

if [ "$RULE_TABLE_EXISTS" = "yes" ]; then
  DAY9_RULE_MISSING=$($COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -At' <<'SQL'
with expected_rules(rule_id) as (
  values
  ('DET-006'),
  ('DET-007'),
  ('DET-008')
)
select 'missing detection rule: ' || e.rule_id
from expected_rules e
where not exists (
  select 1 from detection_rule_registry d
  where d.id = e.rule_id
)
order by 1;
SQL
)
  if [ -z "$DAY9_RULE_MISSING" ]; then
    echo "No missing Day 9 detection rules found."
  else
    echo "$DAY9_RULE_MISSING"
    DAY9_MISSING_COUNT=$((DAY9_MISSING_COUNT + $(echo "$DAY9_RULE_MISSING" | grep -c .)))
  fi
else
  echo "missing table: detection_rule_registry"
  DAY9_MISSING_COUNT=$((DAY9_MISSING_COUNT + 1))
fi

echo
echo "=== Day 9 files missing ==="

for f in \
  enrich-fortinet-events.sh \
  enrich-waf-events.sh \
  enrich-events.sh \
  promote-enriched-alerts.sh \
  promote-enriched-alerts-locked.sh \
  grafana-dashboards/parser-quality-dashboard.json
do
  if [ ! -e "$f" ]; then
    echo "missing file: $f"
    DAY9_MISSING_COUNT=$((DAY9_MISSING_COUNT + 1))
  fi
done

echo
echo "=== Day 9 cron missing ==="

CRON_TEXT="$(crontab -l 2>/dev/null || true)"

for c in \
  enrich-events \
  promote-enriched-alerts
do
  if ! echo "$CRON_TEXT" | grep -q "$c"; then
    echo "missing cron: $c"
    DAY9_MISSING_COUNT=$((DAY9_MISSING_COUNT + 1))
  fi
done

echo
echo "=== Day 9 live data note ==="

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  case
    when count(*) = 0 then 'NOTE: No live events in last 24 hours. Day 9 may be installed correctly, but live enrichment cannot show operational data.'
    when count(*) filter (where parser_name is not null) > 0 then 'PASS: Live Day 9 enrichment data exists.'
    else 'ATTENTION: Events exist in last 24 hours but parser_name is not populated.'
  end as day9_live_data_status,
  count(*) as events_24h,
  count(*) filter (where parser_name is not null) as parsed_events_24h,
  count(*) filter (where vendor = 'fortinet') as fortinet_events_24h,
  count(*) filter (where normalized_source_type = 'waf') as waf_events_24h
from threat_events
where timestamp > now() - interval '24 hours';
SQL

echo
echo "=== Final Day 9 result ==="

if [ "$DAY9_MISSING_COUNT" -eq 0 ]; then
  echo "PASS: No missing Day 9 structural items found."
else
  echo "ATTENTION: $DAY9_MISSING_COUNT Day 9 missing item(s) found. Review the list above."
fi

echo "============================================================"
