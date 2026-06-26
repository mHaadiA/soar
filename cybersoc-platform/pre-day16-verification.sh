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

psql_exec() {
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

psql_at() {
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off -At'
}

table_exists() {
  local table_name="$1"
  local result
  result=$(psql_at <<SQL
select case when to_regclass('public.${table_name}') is null then 'no' else 'yes' end;
SQL
)
  [ "$result" = "yes" ]
}

echo
echo "============================================================"
echo "CyberSOC Pre-Day-16 Verification"
echo "============================================================"

echo
echo "=== 1. Container health ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -E 'frontend|api-shim|backend|postgres|redis|grafana|wazuh|elasticsearch' || true

echo
echo "=== 2. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/pre-day16-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 3. Expected core tables found ==="
psql_exec <<'SQL'
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'threat_events',
    'alerts',
    'incidents',
    'integrations',
    'log_source_register',
    'detection_rule_registry',
    'soc_playbooks',
    'endpoint_inventory',
    'endpoint_onboarding_tasks',
    'endpoint_security_baseline',
    'soc_asset_risk_register',
    'soc_vulnerability_findings',
    'soc_remediation_tasks',
    'soc_threat_iocs',
    'soc_ioc_matches',
    'soc_blocklist_requests',
    'soc_soar_action_catalog',
    'soc_soar_recommendations',
    'soc_soar_executions',
    'soc_maturity_domains',
    'soc_maturity_assessments',
    'soc_compliance_mappings',
    'soc_executive_risk_register'
  )
order by table_name;
SQL

echo
echo "=== 4. Core data counts ==="
for t in \
  threat_events \
  alerts \
  incidents \
  integrations \
  log_source_register \
  detection_rule_registry \
  soc_playbooks \
  endpoint_inventory \
  soc_vulnerability_findings \
  soc_threat_iocs \
  soc_ioc_matches \
  soc_soar_recommendations \
  soc_maturity_domains \
  soc_compliance_mappings
do
  if table_exists "$t"; then
    psql_at <<SQL
select '$t | ' || count(*) from $t;
SQL
  else
    echo "$t | MISSING"
  fi
done

echo
echo "============================================================"
echo "DAY 9 SPECIAL VERIFICATION"
echo "============================================================"

echo
echo "=== 5. Day 9 enrichment columns in threat_events ==="
if table_exists threat_events; then
  psql_exec <<'SQL'
select column_name
from information_schema.columns
where table_schema = 'public'
  and table_name = 'threat_events'
  and column_name in (
    'vendor',
    'product',
    'device_name',
    'device_id',
    'event_action',
    'policy_id',
    'service_name',
    'src_ip',
    'dst_ip',
    'src_port',
    'dst_port',
    'src_interface',
    'dst_interface',
    'src_country',
    'dst_country',
    'url',
    'http_method',
    'waf_rule_id',
    'application',
    'application_category',
    'normalized_source_type',
    'parser_version',
    'parsed_fields',
    'parser_name',
    'parser_quality',
    'normalized_type',
    'normalized_severity'
  )
order by column_name;
SQL
else
  echo "threat_events table missing"
fi

echo
echo "=== 6. Day 9 helper function check ==="
psql_exec <<'SQL'
select proname as function_name
from pg_proc
where proname in ('extract_log_kv')
order by proname;
SQL

echo
echo "=== 7. Day 9 parser quality views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_parser_quality_summary',
    'vw_fortinet_event_summary',
    'vw_waf_event_summary',
    'vw_top_talkers_24h',
    'vw_top_targets_24h'
  )
order by table_name;
SQL

echo
echo "=== 8. Day 9 detection rules DET-006 to DET-008 ==="
if table_exists detection_rule_registry; then
  psql_exec <<'SQL'
select id, name, severity, source_type, event_type, enabled
from detection_rule_registry
where id in ('DET-006','DET-007','DET-008')
order by id;
SQL
else
  echo "detection_rule_registry table missing"
fi

echo
echo "=== 9. Day 9 enrichment data status ==="
if table_exists threat_events; then
  psql_exec <<'SQL'
select
  count(*) as total_events_24h,
  count(*) filter (where vendor is not null) as vendor_enriched,
  count(*) filter (where product is not null) as product_enriched,
  count(*) filter (where src_ip is not null) as src_ip_enriched,
  count(*) filter (where dst_ip is not null) as dst_ip_enriched,
  count(*) filter (where event_action is not null) as action_enriched,
  count(*) filter (where device_name is not null) as device_enriched,
  count(*) filter (where parser_name is not null) as parser_enriched,
  count(*) filter (where parsed_fields is not null and parsed_fields <> '{}'::jsonb) as parsed_fields_enriched
from threat_events
where timestamp > now() - interval '24 hours';
SQL

  if psql_at <<'SQL' | grep -q '^yes$'
select case when to_regclass('public.vw_parser_quality_summary') is null then 'no' else 'yes' end;
SQL
  then
    psql_exec <<'SQL'
select *
from vw_parser_quality_summary
order by events_24h desc
limit 20;
SQL
  else
    echo "vw_parser_quality_summary missing"
  fi
else
  echo "threat_events table missing"
fi

echo
echo "=== 10. Day 9 scripts and dashboard files ==="
ls -lh \
  enrich-fortinet-events.sh \
  enrich-waf-events.sh \
  enrich-events.sh \
  promote-enriched-alerts.sh \
  promote-enriched-alerts-locked.sh \
  grafana-dashboards/parser-quality-dashboard.json 2>/dev/null || true

echo
echo "=== 11. Day 9 cron jobs ==="
crontab -l | grep -E 'enrich-events|promote-enriched-alerts' || true

echo
echo "============================================================"
echo "OTHER DAYS 10-15 VERIFICATION"
echo "============================================================"

echo
echo "=== 12. Endpoint / Wazuh / AD views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_endpoint_visibility',
    'vw_endpoint_onboarding_status',
    'vw_endpoint_task_queue',
    'vw_endpoint_security_baseline_summary',
    'vw_identity_event_summary',
    'vw_ad_failed_logons_24h',
    'vw_privileged_account_changes',
    'vw_powershell_activity_24h',
    'vw_identity_top_accounts_24h',
    'vw_identity_alert_summary'
  )
order by table_name;
SQL

echo
echo "=== 13. Vulnerability views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_vulnerability_kpis',
    'vw_asset_exposure_score',
    'vw_critical_vulnerability_queue',
    'vw_remediation_queue',
    'vw_vulnerabilities_by_department',
    'vw_vulnerability_exception_review'
  )
order by table_name;
SQL

echo
echo "=== 14. Threat intelligence views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_ti_kpis',
    'vw_ioc_inventory',
    'vw_ioc_match_summary',
    'vw_ti_alert_summary',
    'vw_blocklist_workflow',
    'vw_ti_sources_health'
  )
order by table_name;
SQL

echo
echo "=== 15. SOAR views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_soar_kpis',
    'vw_soar_recommendation_queue',
    'vw_soar_execution_queue',
    'vw_containment_export_history',
    'vw_soar_audit_recent'
  )
order by table_name;
SQL

echo
echo "=== 16. Executive / governance views ==="
psql_exec <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_executive_soc_kpis',
    'vw_soc_maturity_scorecard',
    'vw_compliance_status_summary',
    'vw_compliance_control_detail',
    'vw_executive_risk_summary',
    'vw_executive_top_risks',
    'vw_management_action_tracker'
  )
order by table_name;
SQL

echo
echo "=== 17. Dashboard JSON files ==="
ls -lh grafana-dashboards/*.json 2>/dev/null | grep -E \
'parser-quality|endpoint-visibility|identity-threat|vulnerability-risk|threat-intelligence|soar-automation|executive-soc-scorecard|production-readiness|soc-reporting' || true

echo
echo "=== 18. Automation cron jobs ==="
crontab -l | grep -E \
'promote-alerts|promote-incidents|daily-soc-management-report|create-analyst-tasks|retention|backup-production|enrich-events|promote-enriched-alerts|update-endpoint-heartbeat|enrich-windows-ad-events|promote-identity-alerts|vulnerability-management-runner|threat-intel-runner|soar-runner|weekly-executive-report' || true

echo
echo "=== 19. Management reports and docs ==="
ls -lh reports/daily 2>/dev/null | tail -5 || true
ls -lh reports/executive 2>/dev/null | tail -5 || true
ls -lh MANAGEMENT-REPORTING-PACK.md PRODUCTION-READINESS-CHECKLIST.md 2>/dev/null || true

echo
echo "============================================================"
echo "FINAL SHORT SUMMARY - MISSING ITEMS"
echo "============================================================"

MISSING_COUNT=0

echo
echo "=== Database objects missing ==="

DB_MISSING=$(psql_at <<'SQL'
with expected_tables(table_name) as (
  values
  ('threat_events'),
  ('alerts'),
  ('incidents'),
  ('integrations'),
  ('log_source_register'),
  ('detection_rule_registry'),
  ('soc_playbooks'),
  ('endpoint_inventory'),
  ('endpoint_onboarding_tasks'),
  ('endpoint_security_baseline'),
  ('soc_asset_risk_register'),
  ('soc_vulnerability_findings'),
  ('soc_remediation_tasks'),
  ('soc_threat_iocs'),
  ('soc_ioc_matches'),
  ('soc_blocklist_requests'),
  ('soc_soar_action_catalog'),
  ('soc_soar_recommendations'),
  ('soc_soar_executions'),
  ('soc_maturity_domains'),
  ('soc_maturity_assessments'),
  ('soc_compliance_mappings'),
  ('soc_executive_risk_register')
),
expected_views(table_name) as (
  values
  ('vw_parser_quality_summary'),
  ('vw_fortinet_event_summary'),
  ('vw_waf_event_summary'),
  ('vw_top_talkers_24h'),
  ('vw_top_targets_24h'),
  ('vw_endpoint_visibility'),
  ('vw_endpoint_task_queue'),
  ('vw_identity_event_summary'),
  ('vw_vulnerability_kpis'),
  ('vw_asset_exposure_score'),
  ('vw_ti_kpis'),
  ('vw_ioc_match_summary'),
  ('vw_soar_kpis'),
  ('vw_soar_recommendation_queue'),
  ('vw_executive_soc_kpis'),
  ('vw_soc_maturity_scorecard')
)
select 'missing table: ' || e.table_name
from expected_tables e
where not exists (
  select 1 from information_schema.tables t
  where t.table_schema = 'public'
    and t.table_name = e.table_name
)
union all
select 'missing view: ' || e.table_name
from expected_views e
where not exists (
  select 1 from information_schema.views v
  where v.table_schema = 'public'
    and v.table_name = e.table_name
)
union all
select 'missing function: extract_log_kv'
where not exists (
  select 1 from pg_proc where proname = 'extract_log_kv'
)
order by 1;
SQL
)

if [ -z "$DB_MISSING" ]; then
  echo "No missing critical database tables/views/functions found."
else
  echo "$DB_MISSING"
  MISSING_COUNT=$((MISSING_COUNT + $(echo "$DB_MISSING" | grep -c .)))
fi

echo
echo "=== Detection rules missing ==="

if table_exists detection_rule_registry; then
  RULE_MISSING=$(psql_at <<'SQL'
with expected_rules(rule_id) as (
  values
  ('DET-006'), ('DET-007'), ('DET-008'),
  ('DET-011'), ('DET-012'), ('DET-013'), ('DET-014'), ('DET-015'), ('DET-016'), ('DET-017'), ('DET-018'),
  ('DET-020')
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
  if [ -z "$RULE_MISSING" ]; then
    echo "No missing critical detection rules found."
  else
    echo "$RULE_MISSING"
    MISSING_COUNT=$((MISSING_COUNT + $(echo "$RULE_MISSING" | grep -c .)))
  fi
else
  echo "Cannot check rules because detection_rule_registry is missing."
fi

echo
echo "=== Script/file items missing ==="

for f in \
  enrich-fortinet-events.sh \
  enrich-waf-events.sh \
  enrich-events.sh \
  promote-enriched-alerts.sh \
  promote-enriched-alerts-locked.sh \
  update-endpoint-heartbeat.sh \
  enrich-windows-ad-events.sh \
  promote-identity-alerts.sh \
  vulnerability-management-runner.sh \
  threat-intel-runner.sh \
  soar-runner.sh \
  weekly-executive-report.sh \
  grafana-dashboards/parser-quality-dashboard.json \
  grafana-dashboards/endpoint-visibility-dashboard.json \
  grafana-dashboards/identity-threat-dashboard.json \
  grafana-dashboards/vulnerability-risk-dashboard.json \
  grafana-dashboards/threat-intelligence-dashboard.json \
  grafana-dashboards/soar-automation-dashboard.json \
  grafana-dashboards/executive-soc-scorecard.json \
  MANAGEMENT-REPORTING-PACK.md
do
  if [ ! -e "$f" ]; then
    echo "missing file: $f"
    MISSING_COUNT=$((MISSING_COUNT + 1))
  fi
done

echo
echo "=== Cron items missing ==="

CRON_TEXT="$(crontab -l 2>/dev/null || true)"

for c in \
  enrich-events \
  promote-enriched-alerts \
  update-endpoint-heartbeat \
  enrich-windows-ad-events \
  promote-identity-alerts \
  vulnerability-management-runner \
  threat-intel-runner \
  soar-runner \
  weekly-executive-report
do
  if ! echo "$CRON_TEXT" | grep -q "$c"; then
    echo "missing cron: $c"
    MISSING_COUNT=$((MISSING_COUNT + 1))
  fi
done

echo
echo "=== Final result ==="

if [ "$MISSING_COUNT" -eq 0 ]; then
  echo "PASS: No missing critical items found before Day 16."
else
  echo "ATTENTION: $MISSING_COUNT missing item(s) found. Review the list above before proceeding to Day 16."
fi

echo "============================================================"
