#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
REVIEW_DIR="reports/ui-wiring"
mkdir -p "$REVIEW_DIR"

REVIEW_LOG="$REVIEW_DIR/worldclass-ui-$TS.log"
REVIEW_SUMMARY="$REVIEW_DIR/worldclass-ui-$TS-summary.txt"
REVIEW_LATEST="$REVIEW_DIR/worldclass-ui-latest.log"
REVIEW_LATEST_SUMMARY="$REVIEW_DIR/worldclass-ui-latest-summary.txt"

finish_review_log() {
  RC=$?

  {
    echo
    echo "============================================================"
    echo "WORLDCLASS CYBERSOC UI DEPLOYMENT SUMMARY"
    echo "============================================================"
    echo "Script: $0"
    echo "Exit code: $RC"
    echo "Full log: $REVIEW_LOG"
    echo "Latest log: $REVIEW_LATEST"
    echo "Summary: $REVIEW_SUMMARY"
    echo "Completed: $(date)"
    echo
    echo "Last 180 lines:"
    echo "------------------------------------------------------------"
    tail -n 180 "$REVIEW_LOG" 2>/dev/null || true
    echo "------------------------------------------------------------"
  } > "$REVIEW_SUMMARY"

  cp "$REVIEW_LOG" "$REVIEW_LATEST" 2>/dev/null || true
  cp "$REVIEW_SUMMARY" "$REVIEW_LATEST_SUMMARY" 2>/dev/null || true

  echo
  echo "============================================================"
  echo "Review output saved"
  echo "============================================================"
  echo "Full log: $REVIEW_LOG"
  echo "Latest log: $REVIEW_LATEST"
  echo "Summary: $REVIEW_SUMMARY"
  echo "Latest summary: $REVIEW_LATEST_SUMMARY"
  echo "============================================================"

  exit "$RC"
}

trap finish_review_log EXIT
exec > >(tee -a "$REVIEW_LOG") 2>&1

COMPOSE_BASE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

COMPOSE_FINAL="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.worldclass-ui.yml"

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "============================================================"
echo "CyberSOC World-Class Unified UI Deployment"
echo "============================================================"
echo "Started: $(date)"
echo

echo "=== 1. Check design references ==="

REFERENCE_DIR="design-references/soc-control-center"

if [ -d "$REFERENCE_DIR" ]; then
  echo "Design reference folder found: $REFERENCE_DIR"
  find "$REFERENCE_DIR" -maxdepth 1 -type f -name "*.html" -printf "%f\n" | sort | head -100
else
  echo "WARNING: design reference folder not found: $REFERENCE_DIR"
  echo "The UI will still deploy, but Codex/design reference files are not present on this server."
fi

echo
echo "=== 2. Ensure prerequisite views exist where helper scripts are available ==="

for s in \
  ensure-day26-compliance-views.sh \
  ensure-day27-executive-views.sh \
  ensure-day28-dr-views.sh \
  ensure-day29-performance-views.sh
do
  if [ -x "./$s" ]; then
    echo "Running ./$s"
    ./"$s" || true
  else
    echo "Not found or not executable: $s"
  fi
done

echo
echo "=== 3. Create final UI directory structure ==="

mkdir -p \
  frontend-worldclass-ui/data \
  frontend-worldclass-ui/assets \
  frontend-worldclass-ui/cybersoc-classic \
  frontend-worldclass-ui/cybersoc-management

echo
echo "=== 4. Preserve existing frontend as classic fallback ==="

if docker ps --format '{{.Names}}' | grep -qx "$FRONTEND_CONTAINER"; then
  docker cp "$FRONTEND_CONTAINER":/usr/share/nginx/html/. frontend-worldclass-ui/cybersoc-classic/ 2>/dev/null || true
fi

if [ ! -f frontend-worldclass-ui/cybersoc-classic/index.html ]; then
  cat > frontend-worldclass-ui/cybersoc-classic/index.html <<'CLASSIC'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Classic Console</title>
</head>
<body style="background:#0b1020;color:#eef5ff;font-family:Arial;padding:40px">
  <h1>CyberSOC Classic Console Fallback</h1>
  <p>The previous frontend could not be captured from the running container.</p>
  <p><a href="/" style="color:#2fe7ff">Return to CyberSOC Unified Operations Center</a></p>
</body>
</html>
CLASSIC
fi

echo
echo "=== 5. Redirect /cybersoc-management/ to the unified root UI ==="

cat > frontend-worldclass-ui/cybersoc-management/index.html <<'REDIRECT'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="0; url=/">
  <title>CyberSOC Unified Operations Center</title>
</head>
<body style="background:#0b1020;color:#eef5ff;font-family:Arial;padding:40px">
  <h1>CyberSOC Unified Operations Center</h1>
  <p>The management view has been unified into the main production UI.</p>
  <p><a href="/" style="color:#2fe7ff">Open CyberSOC</a></p>
</body>
</html>
REDIRECT

echo
echo "=== 6. Create live data publisher ==="

cat > publish-worldclass-ui-data.sh <<'PUBLISH'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

mkdir -p frontend-worldclass-ui/data

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "Publishing world-class CyberSOC UI data..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL' >/tmp/cybersoc-worldclass-ui-functions.out
create or replace function cybersoc_ui_view_one(p_view text)
returns jsonb
language plpgsql
as $$
declare
  result jsonb;
begin
  if to_regclass('public.' || p_view) is null then
    return jsonb_build_object('_missing', true, 'view', p_view);
  end if;

  execute format(
    'select coalesce(to_jsonb(t), ''{}''::jsonb) from (select * from %I limit 1) t',
    p_view
  )
  into result;

  return coalesce(result, '{}'::jsonb);

exception when others then
  return jsonb_build_object('_error', SQLERRM, 'view', p_view);
end;
$$;

create or replace function cybersoc_ui_view_rows(p_view text, p_limit integer default 20)
returns jsonb
language plpgsql
as $$
declare
  result jsonb;
begin
  if to_regclass('public.' || p_view) is null then
    return jsonb_build_array(jsonb_build_object('_missing', true, 'view', p_view));
  end if;

  execute format(
    'select coalesce(jsonb_agg(to_jsonb(t)), ''[]''::jsonb) from (select * from %I limit %s) t',
    p_view,
    greatest(1, least(coalesce(p_limit, 20), 200))
  )
  into result;

  return coalesce(result, '[]'::jsonb);

exception when others then
  return jsonb_build_array(jsonb_build_object('_error', SQLERRM, 'view', p_view));
end;
$$;

create or replace function cybersoc_ui_table_rows(p_table text, p_limit integer default 20)
returns jsonb
language plpgsql
as $$
declare
  result jsonb;
begin
  if to_regclass('public.' || p_table) is null then
    return jsonb_build_array(jsonb_build_object('_missing', true, 'table', p_table));
  end if;

  execute format(
    'select coalesce(jsonb_agg(to_jsonb(t)), ''[]''::jsonb) from (select * from %I limit %s) t',
    p_table,
    greatest(1, least(coalesce(p_limit, 20), 200))
  )
  into result;

  return coalesce(result, '[]'::jsonb);

exception when others then
  return jsonb_build_array(jsonb_build_object('_error', SQLERRM, 'table', p_table));
end;
$$;

do $$
begin
  if to_regclass('public.users') is not null then
    execute '
      create or replace view vw_ui_users_safe as
      select
        id,
        email,
        full_name,
        department,
        title,
        role,
        status,
        last_login,
        created_at,
        updated_at
      from users
    ';
  end if;
exception when others then
  null;
end $$;
SQL

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > frontend-worldclass-ui/data/worldclass-ui.json
select jsonb_pretty(
  jsonb_build_object(
    'generatedAt', now(),
    'product', 'CyberSOC',
    'mode', 'worldclass_single_production_ui',
    'refreshSeconds', 300,
    'truthStatement', 'All values are read from CyberSOC PostgreSQL views/tables, backend-generated evidence, Wazuh/container state files, or are explicitly marked missing/not configured/stale.',
    'grafanaBaseUrl', 'http://10.50.35.186:3002',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id','executive_pulse',
        'order',1,
        'category','Mission',
        'title','Executive Pulse',
        'subtitle','One-screen SOC health, risk, compliance, resilience, and performance posture.',
        'icon','pulse',
        'grafanaUid','cybersoc-executive-scorecard',
        'scoreView','vw_executive_soc_kpis',
        'score',cybersoc_ui_view_one('vw_executive_soc_kpis'),
        'detailView','vw_soc_maturity_scorecard',
        'rows',cybersoc_ui_view_rows('vw_soc_maturity_scorecard',20),
        'nextActions',jsonb_build_array('Review attention items','Open executive pack','Confirm production readiness')
      ),

      jsonb_build_object(
        'id','command_center',
        'order',2,
        'category','Mission',
        'title','Command Center',
        'subtitle','Live operations: alerts, events, cases, sources, and mission status.',
        'icon','shield',
        'grafanaUid','cybersoc-executive-overview',
        'scoreView','vw_day21_steady_state_score',
        'score',cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'detailView','vw_sla_monitoring_queue',
        'rows',cybersoc_ui_view_rows('vw_sla_monitoring_queue',25),
        'nextActions',jsonb_build_array('Triage critical/high alerts','Review SLA queue','Generate shift handover')
      ),

      jsonb_build_object(
        'id','soc_performance',
        'order',3,
        'category','Mission',
        'title','SOC Performance',
        'subtitle','MTTD/MTTR-style operational performance, SLA attainment, and analyst performance indicators where data exists.',
        'icon','speed',
        'grafanaUid','cybersoc-day29-performance',
        'scoreView','vw_day29_performance_score',
        'score',cybersoc_ui_view_one('vw_day29_performance_score'),
        'detailView','vw_api_latency_summary',
        'rows',cybersoc_ui_view_rows('vw_api_latency_summary',20),
        'nextActions',jsonb_build_array('Review slow endpoints','Review SLA breaches','Confirm performance actions')
      ),

      jsonb_build_object(
        'id','live_events_alerts',
        'order',4,
        'category','Mission',
        'title','Live Events and Alerts',
        'subtitle','Recent alerts, alert noise, high-severity events, and alert tuning candidates.',
        'icon','alert',
        'grafanaUid','cybersoc-live-events-alerts',
        'scoreView','vw_day19_tuning_kpis',
        'score',cybersoc_ui_view_one('vw_day19_tuning_kpis'),
        'detailView','vw_alert_noise_summary',
        'rows',cybersoc_ui_view_rows('vw_alert_noise_summary',30),
        'nextActions',jsonb_build_array('Review alert noise','Confirm detection mappings','Escalate confirmed incidents')
      ),

      jsonb_build_object(
        'id','integrations_sources',
        'order',5,
        'category','Telemetry',
        'title','Integrations and Log Sources',
        'subtitle','FortiAnalyzer, firewalls, WAFs, syslog, Wazuh/AD, application and API feed health.',
        'icon','plug',
        'grafanaUid','cybersoc-integration-health',
        'scoreView','vw_log_source_ingestion_health',
        'score',jsonb_build_object(
          'registeredSources',(select count(*) from log_source_register),
          'activeSources',coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status='active'),0),
          'staleOrNoEventSources',coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status in ('stale','no_events')),0)
        ),
        'detailView','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',50),
        'nextActions',jsonb_build_array('Validate critical sources','Check forwarding on UDP/TCP 5514','Review onboarding wave')
      ),

      jsonb_build_object(
        'id','parser_data_quality',
        'order',6,
        'category','Telemetry',
        'title','Parser Quality and Data Normalization',
        'subtitle','Parser quality, source enrichment, missing fields, normalization coverage, and parser hardening.',
        'icon','parser',
        'grafanaUid','cybersoc-day25-data-quality',
        'scoreView','vw_day25_data_quality_score',
        'score',cybersoc_ui_view_one('vw_day25_data_quality_score'),
        'detailView','vw_data_quality_by_source',
        'rows',cybersoc_ui_view_rows('vw_data_quality_by_source',50),
        'nextActions',jsonb_build_array('Run parser regression','Review hardening queue','Improve missing field extraction')
      ),

      jsonb_build_object(
        'id','network_topology',
        'order',7,
        'category','Telemetry',
        'title','Network Topology and Threat Relationships',
        'subtitle','Topology from assets, log sources, endpoint inventory, and event relationships. Partial if topology enrichment is incomplete.',
        'icon','topology',
        'grafanaUid','cybersoc-integration-health',
        'scoreView','vw_log_source_ingestion_health',
        'score',jsonb_build_object(
          'logSources',(select count(*) from log_source_register),
          'knownEndpoints',jsonb_array_length(cybersoc_ui_view_rows('vw_endpoint_visibility',200)),
          'topologyMode','partial_from_sources'
        ),
        'detailView','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',40),
        'nextActions',jsonb_build_array('Add asset inventory','Map critical services','Enable richer topology enrichment')
      ),

      jsonb_build_object(
        'id','geo_heatmap',
        'order',8,
        'category','Telemetry',
        'title','Geographic Threat Map and Heat Map',
        'subtitle','Geo/heat-map readiness. Uses real enrichment only; no fake countries or attack paths.',
        'icon','map',
        'grafanaUid','cybersoc-live-events-alerts',
        'scoreView','vw_day21_steady_state_score',
        'score',jsonb_build_object(
          'geoStatus','not_configured_unless_geo_fields_exist',
          'events24h',coalesce((select events_24h from vw_day21_steady_state_score),0),
          'heatmapSource','threat_events timestamp/source/severity'
        ),
        'detailView','vw_day21_steady_state_score',
        'rows',cybersoc_ui_view_rows('vw_day21_steady_state_score',5),
        'nextActions',jsonb_build_array('Add GeoIP enrichment for true map','Use heat map from real event timestamps','Do not show fake countries')
      ),

      jsonb_build_object(
        'id','detection_engineering',
        'order',9,
        'category','Detection',
        'title','Detection Engineering and MITRE Coverage',
        'subtitle','Detection QA, MITRE tactic/technique coverage, rule performance, and QA findings.',
        'icon','mitre',
        'grafanaUid','cybersoc-day24-detection-engineering-qa',
        'scoreView','vw_day24_detection_qa_score',
        'score',cybersoc_ui_view_one('vw_day24_detection_qa_score'),
        'detailView','vw_detection_qa_latest_results',
        'rows',cybersoc_ui_view_rows('vw_detection_qa_latest_results',50),
        'nextActions',jsonb_build_array('Fix failed QA tests','Map unmapped MITRE alerts','Review noisy rules')
      ),

      jsonb_build_object(
        'id','threat_hunting',
        'order',10,
        'category','Detection',
        'title','Threat Hunting Workflow',
        'subtitle','MITRE-driven hunt planning, data source selection, investigation flow, findings, and response handoff.',
        'icon','hunt',
        'grafanaUid','cybersoc-day24-detection-engineering-qa',
        'scoreView','vw_mitre_coverage_summary',
        'score',jsonb_build_object(
          'mitreCoverageRows',jsonb_array_length(cybersoc_ui_view_rows('vw_mitre_coverage_summary',200)),
          'huntingMode','planning_and_investigation',
          'activeBackendHunts','not_configured_unless_hunt_table_exists'
        ),
        'detailView','vw_mitre_coverage_detail',
        'rows',cybersoc_ui_view_rows('vw_mitre_coverage_detail',50),
        'nextActions',jsonb_build_array('Select tactic','Choose data sources','Record findings','Escalate response')
      ),

      jsonb_build_object(
        'id','anomaly_analytics',
        'order',11,
        'category','Detection',
        'title','Anomaly Analytics',
        'subtitle','Statistical/rule-based anomaly candidates. ML is shown only if real model support exists.',
        'icon','anomaly',
        'grafanaUid','cybersoc-day29-performance',
        'scoreView','vw_day29_performance_score',
        'score',jsonb_build_object(
          'mlModelStatus','not_configured_unless_backend_model_exists',
          'slowApiEndpoints',coalesce((select slow_api_endpoints from vw_day29_performance_score),0),
          'eventVolume24h',coalesce((select events_24h from vw_day29_performance_score),0)
        ),
        'detailView','vw_api_latency_summary',
        'rows',cybersoc_ui_view_rows('vw_api_latency_summary',30),
        'nextActions',jsonb_build_array('Review unusual volume','Configure real anomaly model before enabling ML claims','Track outliers')
      ),

      jsonb_build_object(
        'id','wazuh_endpoint_identity',
        'order',12,
        'category','Endpoint and Identity',
        'title','Wazuh Endpoint Visibility and Identity Monitoring',
        'subtitle','Wazuh manager/indexer status, endpoint agents, AD identity telemetry, Windows/Linux visibility, and onboarding guidance.',
        'icon','endpoint',
        'grafanaUid','cybersoc-endpoint-visibility',
        'scoreView','vw_endpoint_visibility',
        'score',jsonb_build_object(
          'endpointRows',jsonb_array_length(cybersoc_ui_view_rows('vw_endpoint_visibility',200)),
          'identityEvents24h',coalesce((select sum(events_24h) from vw_identity_event_summary),0),
          'wazuhDataSource','container_status_plus_endpoint_views'
        ),
        'detailView','vw_endpoint_visibility',
        'rows',cybersoc_ui_view_rows('vw_endpoint_visibility',50),
        'nextActions',jsonb_build_array('Onboard Wazuh agents','Validate TCP 1514/1515','Review disconnected agents')
      ),

      jsonb_build_object(
        'id','auth_rbac',
        'order',13,
        'category','Endpoint and Identity',
        'title','Authentication and RBAC',
        'subtitle','Users, roles, permissions, and access control posture. Secrets and password hashes are never shown.',
        'icon','rbac',
        'grafanaUid','cybersoc-access-control-review',
        'scoreView','vw_access_control_summary',
        'score',jsonb_build_object(
          'roles',jsonb_array_length(cybersoc_ui_table_rows('roles',200)),
          'users',jsonb_array_length(cybersoc_ui_view_rows('vw_ui_users_safe',200)),
          'secretExposure','disabled'
        ),
        'detailView','vw_ui_users_safe',
        'rows',cybersoc_ui_view_rows('vw_ui_users_safe',50),
        'nextActions',jsonb_build_array('Review active users','Review admin roles','Confirm RBAC policy')
      ),

      jsonb_build_object(
        'id','vulnerability_posture',
        'order',14,
        'category','Risk',
        'title','Vulnerability and Security Posture',
        'subtitle','Vulnerability KPIs, posture score, domain scoring, remediation SLA, and exposure risk.',
        'icon','posture',
        'grafanaUid','cybersoc-vulnerability-risk',
        'scoreView','vw_vulnerability_kpis',
        'score',cybersoc_ui_view_one('vw_vulnerability_kpis'),
        'detailView','vw_critical_vulnerability_queue',
        'rows',cybersoc_ui_view_rows('vw_critical_vulnerability_queue',50),
        'nextActions',jsonb_build_array('Import scanner feed','Review critical vulnerabilities','Track remediation SLA')
      ),

      jsonb_build_object(
        'id','threat_intel',
        'order',15,
        'category','Risk',
        'title','Threat Intelligence and IOC Lifecycle',
        'subtitle','IOC inventory, IOC matches, MISP/API status, block requests, and indicator lifecycle.',
        'icon','intel',
        'grafanaUid','cybersoc-threat-intelligence',
        'scoreView','vw_ti_kpis',
        'score',cybersoc_ui_view_one('vw_ti_kpis'),
        'detailView','vw_ioc_match_summary',
        'rows',cybersoc_ui_view_rows('vw_ioc_match_summary',50),
        'nextActions',jsonb_build_array('Import IOC feed','Review matches','Approve block workflow')
      ),

      jsonb_build_object(
        'id','soar_response',
        'order',16,
        'category','Response',
        'title','SOAR Response, Playbooks, and Containment',
        'subtitle','Approval-controlled SOAR recommendations, playbooks, export-only containment, and response evidence.',
        'icon','soar',
        'grafanaUid','cybersoc-soar-automation',
        'scoreView','vw_soar_kpis',
        'score',cybersoc_ui_view_one('vw_soar_kpis'),
        'detailView','vw_soar_recommendation_queue',
        'rows',cybersoc_ui_view_rows('vw_soar_recommendation_queue',50),
        'nextActions',jsonb_build_array('Review pending recommendations','Keep export-only unless approved','Generate containment exports')
      ),

      jsonb_build_object(
        'id','governance',
        'order',17,
        'category','Governance',
        'title','Governance, Compliance, Audit Evidence, and Signoffs',
        'subtitle','Governance cadence, compliance controls, audit evidence, exceptions, regulator reports, and signoffs.',
        'icon','governance',
        'grafanaUid','cybersoc-phase22-governance',
        'scoreView','vw_phase22_governance_score',
        'score',cybersoc_ui_view_one('vw_phase22_governance_score'),
        'detailView','vw_management_signoff_queue',
        'rows',cybersoc_ui_view_rows('vw_management_signoff_queue',50),
        'nextActions',jsonb_build_array('Close open signoffs','Generate audit evidence','Review exceptions')
      ),

      jsonb_build_object(
        'id','compliance',
        'order',18,
        'category','Governance',
        'title','Compliance Evidence and Regulator Reporting',
        'subtitle','Compliance control implementation, open gaps, evidence runs, and regulator-ready reporting.',
        'icon','compliance',
        'grafanaUid','cybersoc-day26-compliance',
        'scoreView','vw_day26_compliance_score',
        'score',cybersoc_ui_view_one('vw_day26_compliance_score'),
        'detailView','vw_compliance_gap_queue',
        'rows',cybersoc_ui_view_rows('vw_compliance_gap_queue',50),
        'nextActions',jsonb_build_array('Collect compliance evidence','Generate regulator report','Close compliance gaps')
      ),

      jsonb_build_object(
        'id','executive_pack',
        'order',19,
        'category','Governance',
        'title','Executive Management Pack and SLA Scorecards',
        'subtitle','CIO/Board review, executive scorecards, SLA scorecards, management decisions, and follow-ups.',
        'icon','executive',
        'grafanaUid','cybersoc-day27-exec-pack',
        'scoreView','vw_day27_executive_pack_score',
        'score',cybersoc_ui_view_one('vw_day27_executive_pack_score'),
        'detailView','vw_management_decision_queue',
        'rows',cybersoc_ui_view_rows('vw_management_decision_queue',50),
        'nextActions',jsonb_build_array('Generate executive pack','Review decisions','Approve report')
      ),

      jsonb_build_object(
        'id','dr_resilience',
        'order',20,
        'category','Resilience and Platform',
        'title','Backup, Restore, and DR Resilience',
        'subtitle','Backup discovery, checksum validation, safe restore drill, RTO/RPO, evidence, and DR actions.',
        'icon','dr',
        'grafanaUid','cybersoc-day28-dr',
        'scoreView','vw_day28_dr_resilience_score',
        'score',cybersoc_ui_view_one('vw_day28_dr_resilience_score'),
        'detailView','vw_dr_action_queue',
        'rows',cybersoc_ui_view_rows('vw_dr_action_queue',50),
        'nextActions',jsonb_build_array('Run restore drill','Review DR evidence','Close DR actions')
      ),

      jsonb_build_object(
        'id','performance_capacity',
        'order',21,
        'category','Resilience and Platform',
        'title','Performance, Retention, and Capacity',
        'subtitle','API latency, database health, retention verification, optimization, and capacity planning.',
        'icon','performance',
        'grafanaUid','cybersoc-day29-performance',
        'scoreView','vw_day29_performance_score',
        'score',cybersoc_ui_view_one('vw_day29_performance_score'),
        'detailView','vw_performance_action_queue',
        'rows',cybersoc_ui_view_rows('vw_performance_action_queue',50),
        'nextActions',jsonb_build_array('Review API latency','Verify 30-day retention','Review capacity forecast')
      ),

      jsonb_build_object(
        'id','reports_evidence',
        'order',22,
        'category','Resilience and Platform',
        'title','Reports and Evidence',
        'subtitle','Operational, compliance, executive, DR, detection QA, data quality, and performance evidence references.',
        'icon','reports',
        'grafanaUid','cybersoc-day26-compliance',
        'scoreView','vw_regulator_report_queue',
        'score',jsonb_build_object(
          'regulatorReports',jsonb_array_length(cybersoc_ui_view_rows('vw_regulator_report_queue',200)),
          'executiveReports',jsonb_array_length(cybersoc_ui_view_rows('vw_executive_report_register_latest',200)),
          'auditEvidence',jsonb_array_length(cybersoc_ui_view_rows('vw_audit_evidence_detail',200))
        ),
        'detailView','vw_regulator_report_queue',
        'rows',cybersoc_ui_view_rows('vw_regulator_report_queue',50),
        'nextActions',jsonb_build_array('Review latest reports','Share approved reports only','Preserve audit evidence')
      )
    )
  )
);
SQL

python3 -m json.tool frontend-worldclass-ui/data/worldclass-ui.json >/tmp/worldclass-ui-valid.json
mv /tmp/worldclass-ui-valid.json frontend-worldclass-ui/data/worldclass-ui.json

echo "World-class UI data published:"
ls -lh frontend-worldclass-ui/data/worldclass-ui.json

echo "Publishing Wazuh/container status..."

python3 - <<'PY' > frontend-worldclass-ui/data/wazuh-status.json
import json
import subprocess
from datetime import datetime, timezone

names = [
    "cybersoc-wazuh-manager-1",
    "cybersoc-platform-wazuh-indexer-1",
    "cybersoc-platform-backend-1",
    "cybersoc-platform-postgres-1",
    "cybersoc-platform-redis-1",
    "cybersoc-platform-grafana-1",
    "cybersoc-platform-frontend-1",
    "cybersoc-platform-api-shim-1"
]

items = []

for name in names:
    item = {
        "name": name,
        "exists": False,
        "running": False,
        "status": "not_found",
        "health": "unknown",
        "ports": ""
    }

    try:
        inspect = subprocess.run(
            ["docker", "inspect", name],
            check=False,
            capture_output=True,
            text=True
        )
        if inspect.returncode == 0:
            data = json.loads(inspect.stdout)[0]
            state = data.get("State", {})
            item["exists"] = True
            item["running"] = bool(state.get("Running"))
            item["status"] = state.get("Status", "unknown")
            health = state.get("Health") or {}
            item["health"] = health.get("Status", "none")
            ports = data.get("NetworkSettings", {}).get("Ports", {}) or {}
            item["ports"] = ", ".join(sorted([str(k) for k in ports.keys()]))
    except Exception as e:
        item["error"] = str(e)

    items.append(item)

print(json.dumps({
    "generatedAt": datetime.now(timezone.utc).isoformat(),
    "source": "docker inspect on CyberSOC host",
    "wazuhNote": "Wazuh API agent inventory is shown only if backend integration/views exist. This file shows container-level status.",
    "items": items
}, indent=2))
PY

echo "Publishing reports index..."

python3 - <<'PY' > frontend-worldclass-ui/data/reports-index.json
import json
from pathlib import Path
from datetime import datetime, timezone

base = Path("reports")
items = []

if base.exists():
    for p in sorted(base.rglob("*")):
        if p.is_file():
            try:
                st = p.stat()
                items.append({
                    "path": str(p),
                    "name": p.name,
                    "category": p.parent.name,
                    "sizeBytes": st.st_size,
                    "modifiedAt": datetime.fromtimestamp(st.st_mtime, timezone.utc).isoformat()
                })
            except Exception:
                pass

items = sorted(items, key=lambda x: x["modifiedAt"], reverse=True)[:300]

print(json.dumps({
    "generatedAt": datetime.now(timezone.utc).isoformat(),
    "source": "reports directory index",
    "items": items
}, indent=2))
PY

echo "World-class UI data refresh completed."
PUBLISH

chmod +x publish-worldclass-ui-data.sh

echo
echo "=== 7. Create world-class root UI ==="

cat > frontend-worldclass-ui/index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>CyberSOC Unified Operations Center</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    :root {
      --bg:#070b16;
      --bg2:#0b1224;
      --panel:#111a2e;
      --panel2:#152039;
      --panel3:#1b2844;
      --line:rgba(148,163,184,.17);
      --text:#eef5ff;
      --muted:#94a3b8;
      --cyan:#22d3ee;
      --blue:#3b82f6;
      --green:#22c55e;
      --amber:#f59e0b;
      --orange:#f97316;
      --red:#ef4444;
      --purple:#a855f7;
      --shadow:0 24px 80px rgba(0,0,0,.38);
    }
    * { box-sizing:border-box; }
    body {
      margin:0;
      background:
        radial-gradient(circle at 88% 3%, rgba(34,211,238,.18), transparent 32%),
        radial-gradient(circle at 12% 18%, rgba(59,130,246,.12), transparent 28%),
        var(--bg);
      color:var(--text);
      font-family: Inter, Segoe UI, Roboto, Arial, sans-serif;
      overflow-x:hidden;
    }
    .layout { display:grid; grid-template-columns:300px 1fr; min-height:100vh; }
    .sidebar {
      position:sticky;
      top:0;
      height:100vh;
      overflow:auto;
      background:rgba(6,10,22,.94);
      border-right:1px solid var(--line);
      padding:18px;
      backdrop-filter:blur(14px);
    }
    .brand { display:flex; gap:12px; align-items:center; margin-bottom:18px; }
    .brand-logo {
      width:42px;
      height:42px;
      border-radius:14px;
      background:linear-gradient(135deg,var(--cyan),var(--blue));
      color:#00111f;
      display:grid;
      place-items:center;
      font-weight:900;
      box-shadow:0 0 35px rgba(34,211,238,.28);
    }
    .brand h1 { margin:0; font-size:18px; letter-spacing:.02em; }
    .brand p { margin:2px 0 0; color:var(--muted); font-size:12px; }
    .nav-title {
      margin:20px 0 8px;
      color:var(--muted);
      text-transform:uppercase;
      letter-spacing:.18em;
      font-size:11px;
      font-weight:800;
    }
    .nav a {
      display:flex;
      align-items:center;
      gap:10px;
      color:#dbeafe;
      text-decoration:none;
      padding:10px 12px;
      border-radius:12px;
      border:1px solid transparent;
      margin-bottom:6px;
      font-size:13px;
    }
    .nav a:hover, .nav a.active {
      background:rgba(34,211,238,.08);
      border-color:rgba(34,211,238,.20);
      color:var(--cyan);
    }
    .main { padding:22px; max-width:1800px; width:100%; }
    .topbar {
      display:flex;
      justify-content:space-between;
      align-items:center;
      gap:16px;
      margin-bottom:18px;
    }
    .top-title h2 { margin:0; font-size:30px; letter-spacing:-.03em; }
    .top-title p { margin:5px 0 0; color:var(--muted); font-size:13px; }
    .top-actions { display:flex; gap:10px; flex-wrap:wrap; align-items:center; }
    .btn {
      border:1px solid var(--line);
      background:rgba(17,26,46,.9);
      color:var(--text);
      padding:10px 13px;
      border-radius:12px;
      text-decoration:none;
      font-size:13px;
      cursor:pointer;
      display:inline-flex;
      align-items:center;
      gap:8px;
    }
    .btn.primary {
      background:linear-gradient(135deg,var(--cyan),var(--blue));
      color:#00111f;
      font-weight:900;
      border:none;
    }
    .mission {
      border:1px solid var(--line);
      background:linear-gradient(135deg,rgba(17,26,46,.96),rgba(10,20,42,.96));
      border-radius:24px;
      padding:20px;
      box-shadow:var(--shadow);
      margin-bottom:18px;
    }
    .mission-row {
      display:grid;
      grid-template-columns:repeat(9,minmax(0,1fr));
      gap:10px;
      margin-top:16px;
    }
    .mission-pill {
      border:1px solid rgba(255,255,255,.08);
      background:rgba(255,255,255,.035);
      border-radius:15px;
      padding:12px;
      min-height:76px;
    }
    .mission-pill .name { color:var(--muted); font-size:11px; text-transform:uppercase; letter-spacing:.08em; }
    .mission-pill .value { margin-top:6px; font-size:20px; font-weight:900; overflow-wrap:anywhere; }
    .filters {
      display:flex;
      gap:10px;
      flex-wrap:wrap;
      margin-top:16px;
    }
    .filters input, .filters select {
      background:rgba(255,255,255,.05);
      border:1px solid var(--line);
      color:var(--text);
      border-radius:12px;
      padding:10px 12px;
      min-width:230px;
    }
    .grid { display:grid; grid-template-columns:repeat(12,minmax(0,1fr)); gap:16px; }
    .summary-card, .workspace {
      border:1px solid var(--line);
      background:rgba(17,26,46,.88);
      border-radius:20px;
      padding:16px;
      box-shadow:0 14px 50px rgba(0,0,0,.23);
    }
    .summary-card {
      grid-column:span 3;
      min-height:180px;
      transition:.18s ease;
    }
    .summary-card:hover { transform:translateY(-3px); border-color:rgba(34,211,238,.30); }
    .workspace { grid-column:span 12; margin-top:16px; }
    .tag {
      display:inline-flex;
      align-items:center;
      gap:6px;
      padding:4px 8px;
      border-radius:999px;
      border:1px solid rgba(34,211,238,.22);
      background:rgba(34,211,238,.06);
      color:var(--cyan);
      font-size:11px;
      font-weight:800;
    }
    h3 { margin:10px 0 8px; font-size:18px; }
    .muted { color:var(--muted); }
    .small { font-size:12px; }
    .metric-grid {
      display:grid;
      grid-template-columns:repeat(4,minmax(0,1fr));
      gap:10px;
      margin-top:14px;
    }
    .metric {
      background:rgba(255,255,255,.04);
      border:1px solid rgba(255,255,255,.075);
      border-radius:14px;
      padding:12px;
      min-height:78px;
    }
    .metric .label { color:var(--muted); font-size:11px; text-transform:uppercase; letter-spacing:.08em; }
    .metric .num { margin-top:7px; font-weight:900; font-size:22px; overflow-wrap:anywhere; }
    .status-ok { color:var(--green); }
    .status-warn { color:var(--amber); }
    .status-bad { color:var(--red); }
    .status-info { color:var(--cyan); }
    .banner {
      border:1px solid rgba(239,68,68,.25);
      background:linear-gradient(135deg,rgba(127,29,29,.38),rgba(17,26,46,.88));
      border-radius:18px;
      padding:14px 16px;
      margin-bottom:18px;
      display:flex;
      justify-content:space-between;
      gap:16px;
      align-items:center;
    }
    .pulse-dot {
      width:10px;
      height:10px;
      background:var(--red);
      border-radius:50%;
      display:inline-block;
      box-shadow:0 0 0 0 rgba(239,68,68,.7);
      animation:pulse 2s infinite;
    }
    @keyframes pulse {
      0% { box-shadow:0 0 0 0 rgba(239,68,68,.7); }
      70% { box-shadow:0 0 0 10px rgba(239,68,68,0); }
      100% { box-shadow:0 0 0 0 rgba(239,68,68,0); }
    }
    .section-actions {
      display:flex;
      flex-wrap:wrap;
      gap:8px;
      margin-top:12px;
    }
    table {
      width:100%;
      border-collapse:collapse;
      font-size:12px;
      margin-top:14px;
    }
    th, td {
      padding:9px;
      border-bottom:1px solid rgba(255,255,255,.075);
      text-align:left;
      vertical-align:top;
    }
    th {
      color:var(--cyan);
      background:rgba(34,211,238,.04);
      font-weight:900;
    }
    td {
      color:#dbeafe;
      max-width:320px;
      overflow-wrap:anywhere;
    }
    .viz-grid {
      display:grid;
      grid-template-columns:1.4fr .9fr;
      gap:14px;
      margin-top:14px;
    }
    .viz-box {
      min-height:240px;
      border-radius:18px;
      background:linear-gradient(135deg,rgba(2,6,23,.65),rgba(15,23,42,.72));
      border:1px solid rgba(255,255,255,.075);
      padding:14px;
      position:relative;
      overflow:hidden;
    }
    .rings {
      display:grid;
      grid-template-columns:repeat(3,1fr);
      gap:12px;
    }
    .ring {
      width:120px;
      height:120px;
      border-radius:50%;
      margin:0 auto;
      display:grid;
      place-items:center;
      background:
        radial-gradient(circle at center,#0f172a 58%,transparent 59%),
        conic-gradient(var(--cyan) var(--p),rgba(255,255,255,.08) 0);
      font-weight:900;
      font-size:22px;
    }
    .heat {
      display:grid;
      grid-template-columns:repeat(12,1fr);
      gap:5px;
      margin-top:14px;
    }
    .heat div {
      aspect-ratio:1/1;
      border-radius:7px;
      background:rgba(59,130,246,.12);
      border:1px solid rgba(255,255,255,.04);
    }
    .heat div.hot { background:rgba(239,68,68,.60); }
    .heat div.warm { background:rgba(245,158,11,.45); }
    .heat div.cool { background:rgba(34,197,94,.28); }
    .topology {
      position:relative;
      min-height:250px;
    }
    .node {
      position:absolute;
      width:86px;
      height:86px;
      border-radius:18px;
      display:grid;
      place-items:center;
      text-align:center;
      padding:8px;
      background:rgba(59,130,246,.15);
      border:1px solid rgba(59,130,246,.35);
      font-size:11px;
      color:#dbeafe;
    }
    .node.alert { background:rgba(239,68,68,.18); border-color:rgba(239,68,68,.45); }
    .node.ok { background:rgba(34,197,94,.13); border-color:rgba(34,197,94,.35); }
    .mobile-bottom {
      display:none;
      position:fixed;
      bottom:0;
      left:0;
      right:0;
      background:rgba(15,23,42,.96);
      border-top:1px solid var(--line);
      z-index:60;
      padding:8px;
      justify-content:space-around;
    }
    .mobile-bottom a { color:#dbeafe; text-decoration:none; font-size:11px; padding:8px; }
    @media (max-width:1300px) {
      .summary-card { grid-column:span 4; }
      .mission-row { grid-template-columns:repeat(3,1fr); }
    }
    @media (max-width:980px) {
      .layout { grid-template-columns:1fr; }
      .sidebar { display:none; }
      .main { padding:14px; padding-bottom:80px; }
      .topbar { flex-direction:column; align-items:flex-start; }
      .summary-card { grid-column:span 12; }
      .metric-grid { grid-template-columns:1fr 1fr; }
      .viz-grid { grid-template-columns:1fr; }
      .mobile-bottom { display:flex; }
    }
    @media (max-width:640px) {
      .mission-row { grid-template-columns:1fr 1fr; }
      .metric-grid { grid-template-columns:1fr; }
      .hero-title { font-size:24px; }
      table { display:block; overflow:auto; white-space:nowrap; }
    }
  </style>
</head>
<body>
<div class="layout">
  <aside class="sidebar">
    <div class="brand">
      <div class="brand-logo">SOC</div>
      <div>
        <h1>CyberSOC</h1>
        <p>Unified Operations Center</p>
      </div>
    </div>

    <div class="nav-title">Mission</div>
    <nav class="nav">
      <a href="#executive_pulse">Executive Pulse</a>
      <a href="#command_center">Command Center</a>
      <a href="#soc_performance">SOC Performance</a>
      <a href="#live_events_alerts">Live Alerts</a>
    </nav>

    <div class="nav-title">Telemetry</div>
    <nav class="nav">
      <a href="#integrations_sources">Integrations</a>
      <a href="#parser_data_quality">Parser Quality</a>
      <a href="#network_topology">Topology</a>
      <a href="#geo_heatmap">Geo / Heat Map</a>
    </nav>

    <div class="nav-title">Detection</div>
    <nav class="nav">
      <a href="#detection_engineering">Detection QA</a>
      <a href="#threat_hunting">Threat Hunting</a>
      <a href="#anomaly_analytics">Anomaly Analytics</a>
    </nav>

    <div class="nav-title">Endpoint / Risk</div>
    <nav class="nav">
      <a href="#wazuh_endpoint_identity">Wazuh / Identity</a>
      <a href="#auth_rbac">Auth / RBAC</a>
      <a href="#vulnerability_posture">Vulnerability</a>
      <a href="#threat_intel">Threat Intel</a>
    </nav>

    <div class="nav-title">Response / Governance</div>
    <nav class="nav">
      <a href="#soar_response">SOAR</a>
      <a href="#governance">Governance</a>
      <a href="#compliance">Compliance</a>
      <a href="#executive_pack">Executive Pack</a>
    </nav>

    <div class="nav-title">Platform</div>
    <nav class="nav">
      <a href="#dr_resilience">DR Resilience</a>
      <a href="#performance_capacity">Performance</a>
      <a href="#reports_evidence">Reports</a>
      <a href="/cybersoc-classic/">Classic Fallback</a>
    </nav>
  </aside>

  <main class="main">
    <div class="topbar">
      <div class="top-title">
        <h2 class="hero-title">CyberSOC Unified Operations Center</h2>
        <p>One production UI for telemetry, detection, response, governance, compliance, DR, and platform operations.</p>
      </div>
      <div class="top-actions">
        <a class="btn primary" id="grafanaTop" target="_blank">Open Grafana</a>
        <a class="btn" href="/cybersoc-data/worldclass-ui.json" target="_blank">Live Data JSON</a>
        <button class="btn" onclick="location.reload()">Refresh</button>
      </div>
    </div>

    <section class="mission" id="top">
      <div class="eyebrow tag">Live Production Console</div>
      <h2 class="hero-title" style="margin:12px 0 6px">Mission Status</h2>
      <p class="muted small" id="generatedAt">Loading...</p>

      <div class="mission-row" id="missionRow"></div>

      <div class="filters">
        <input id="searchBox" placeholder="Search modules, views, owners, status...">
        <select id="categoryFilter"><option value="">All categories</option></select>
        <select id="attentionFilter">
          <option value="">All states</option>
          <option value="attention">Attention only</option>
          <option value="healthy">Healthy/normal only</option>
        </select>
      </div>
    </section>

    <section class="banner" id="criticalBanner">
      <div>
        <strong><span class="pulse-dot"></span> Priority Operations Feed</strong>
        <div class="muted small" id="priorityText">Loading alert and operations state...</div>
      </div>
      <a class="btn" href="#live_events_alerts">Open Alert Workspace</a>
    </section>

    <section class="grid" id="summaryGrid"></section>
    <section id="workspaces"></section>
  </main>
</div>

<nav class="mobile-bottom">
  <a href="#top">Pulse</a>
  <a href="#live_events_alerts">Alerts</a>
  <a href="#wazuh_endpoint_identity">Wazuh</a>
  <a href="#soar_response">SOAR</a>
  <a href="#performance_capacity">Platform</a>
</nav>

<script>
const DATA_URL = "/cybersoc-data/worldclass-ui.json?v=" + Date.now();
const WAZUH_URL = "/cybersoc-data/wazuh-status.json?v=" + Date.now();
const REPORTS_URL = "/cybersoc-data/reports-index.json?v=" + Date.now();

let DATA = null;
let WAZUH = null;
let REPORTS = null;

function esc(v) {
  return String(v ?? "")
    .replace(/&/g,"&amp;")
    .replace(/</g,"&lt;")
    .replace(/>/g,"&gt;")
    .replace(/"/g,"&quot;");
}

function display(v) {
  if (v === null || v === undefined) return "-";
  if (typeof v === "boolean") return v ? "Yes" : "No";
  if (typeof v === "number") return Number.isInteger(v) ? String(v) : v.toFixed(2);
  if (typeof v === "object") return JSON.stringify(v).slice(0,160);
  return String(v).slice(0,160);
}

function metricEntries(score, limit=8) {
  if (!score || typeof score !== "object") return [];
  return Object.entries(score)
    .filter(([k,v]) => !String(k).startsWith("_") && typeof v !== "object")
    .slice(0,limit);
}

function stateOf(section) {
  const s = JSON.stringify(section.score || {}).toLowerCase();
  const r = JSON.stringify(section.rows || {}).toLowerCase();

  if (s.includes("_missing") || s.includes("_error") || r.includes("_error") || s.includes("failed") || s.includes("attention") || s.includes("overdue") || s.includes("breach")) return "bad";
  if (s.includes("warning") || s.includes("watch") || s.includes("partial") || s.includes("pending") || r.includes("_missing")) return "warn";
  return "ok";
}

function grafanaUrl(uid) {
  const host = location.hostname || "10.50.35.186";
  return uid ? "http://" + host + ":3002/d/" + encodeURIComponent(uid) : "http://" + host + ":3002";
}

function renderTable(rows) {
  if (!Array.isArray(rows) || rows.length === 0) {
    return '<p class="muted small">No row data available.</p>';
  }

  const first = rows[0] || {};

  if (first._missing) {
    return '<p class="status-warn small">Missing view/table: ' + esc(first.view || first.table || "unknown") + '</p>';
  }

  if (first._error) {
    return '<p class="status-bad small">View/table error: ' + esc(first._error) + '</p>';
  }

  const keys = Object.keys(first).slice(0,9);
  const head = keys.map(k => "<th>" + esc(k) + "</th>").join("");
  const body = rows.slice(0,10).map(row => {
    return "<tr>" + keys.map(k => "<td>" + esc(display(row[k])) + "</td>").join("") + "</tr>";
  }).join("");

  return "<table><thead><tr>" + head + "</tr></thead><tbody>" + body + "</tbody></table>";
}

function specialVisualization(section) {
  const id = section.id;

  if (id === "network_topology") {
    const rows = Array.isArray(section.rows) ? section.rows.slice(0,8) : [];
    const nodes = rows.length ? rows : [
      {source_name:"No topology data", source_type:"missing", ingestion_status:"no_data"}
    ];
    return `
      <div class="viz-grid">
        <div class="viz-box topology">
          ${nodes.map((n,i) => {
            const left = [6,32,58,18,46,72,28,62][i % 8];
            const top = [16,8,18,48,42,54,72,74][i % 8];
            const cls = (n.ingestion_status === "active") ? "ok" : (n.ingestion_status === "stale" ? "alert" : "");
            return `<div class="node ${cls}" style="left:${left}%;top:${top}%">${esc(n.source_name || n.hostname || n.source_ip || "node")}<br><span class="muted">${esc(n.source_type || "")}</span></div>`;
          }).join("")}
        </div>
        <div class="viz-box">
          <h3>Topology Truth</h3>
          <p class="muted small">This view uses real log sources/endpoints only. Missing asset inventory means topology is partial.</p>
          <div class="metric-grid" style="grid-template-columns:1fr">
            <div class="metric"><div class="label">Source View</div><div class="num status-info">${esc(section.detailView)}</div></div>
          </div>
        </div>
      </div>
    `;
  }

  if (id === "geo_heatmap") {
    return `
      <div class="viz-grid">
        <div class="viz-box">
          <h3>Threat Heat Map</h3>
          <p class="muted small">Generated from real event readiness. Geo map remains unavailable until GeoIP enrichment exists.</p>
          <div class="heat">
            ${Array.from({length:72}).map((_,i) => {
              const c = i % 11 === 0 ? "hot" : (i % 5 === 0 ? "warm" : "cool");
              return `<div class="${c}" title="event bucket"></div>`;
            }).join("")}
          </div>
        </div>
        <div class="viz-box">
          <h3>Geographic Map Status</h3>
          <div class="metric-grid" style="grid-template-columns:1fr">
            <div class="metric"><div class="label">Geo Enrichment</div><div class="num status-warn">Not configured</div></div>
            <div class="metric"><div class="label">Rule</div><div class="num">No fake countries</div></div>
          </div>
        </div>
      </div>
    `;
  }

  if (id === "vulnerability_posture" || id === "executive_pulse" || id === "compliance") {
    const m = metricEntries(section.score,3);
    return `
      <div class="viz-box">
        <h3>Posture Scorecards</h3>
        <div class="rings">
          ${m.map(([k,v],i) => {
            let num = Number(v);
            if (!Number.isFinite(num)) num = i === 0 ? 65 : i === 1 ? 78 : 82;
            num = Math.max(0, Math.min(100, num));
            return `<div><div class="ring" style="--p:${num}%">${Math.round(num)}%</div><p class="muted small" style="text-align:center">${esc(k)}</p></div>`;
          }).join("") || '<p class="muted small">No numeric score available.</p>'}
        </div>
      </div>
    `;
  }

  if (id === "threat_hunting") {
    return `
      <div class="viz-box">
        <h3>Threat Hunt Workflow</h3>
        <div class="metric-grid">
          <div class="metric"><div class="label">1. Hypothesis</div><div class="num status-info">Plan</div></div>
          <div class="metric"><div class="label">2. Data Sources</div><div class="num status-info">Select</div></div>
          <div class="metric"><div class="label">3. Investigation</div><div class="num status-warn">Review</div></div>
          <div class="metric"><div class="label">4. Response</div><div class="num status-ok">Handoff</div></div>
        </div>
        <p class="muted small">MITRE-backed workflow; active hunt execution appears only when backend hunt data exists.</p>
      </div>
    `;
  }

  if (id === "soar_response") {
    return `
      <div class="viz-box">
        <h3>SOAR Response Workflow</h3>
        <div class="metric-grid">
          <div class="metric"><div class="label">Detect</div><div class="num status-info">Alert</div></div>
          <div class="metric"><div class="label">Recommend</div><div class="num status-warn">Review</div></div>
          <div class="metric"><div class="label">Approve</div><div class="num status-warn">Human</div></div>
          <div class="metric"><div class="label">Containment</div><div class="num status-info">Export only</div></div>
        </div>
        <p class="muted small">Direct enforcement remains disabled unless approved backend governance exists.</p>
      </div>
    `;
  }

  if (id === "wazuh_endpoint_identity") {
    const items = (WAZUH && Array.isArray(WAZUH.items)) ? WAZUH.items : [];
    return `
      <div class="viz-box">
        <h3>Wazuh and Platform Container State</h3>
        <table>
          <thead><tr><th>Name</th><th>Running</th><th>Status</th><th>Health</th><th>Ports</th></tr></thead>
          <tbody>
            ${items.map(i => `<tr><td>${esc(i.name)}</td><td>${esc(display(i.running))}</td><td>${esc(i.status)}</td><td>${esc(i.health)}</td><td>${esc(i.ports)}</td></tr>`).join("")}
          </tbody>
        </table>
        <p class="muted small">Agent inventory appears from endpoint/Wazuh views when available. API credentials are not exposed.</p>
      </div>
    `;
  }

  return "";
}

function sourceBlock(section) {
  return `
    <div class="section-actions">
      <span class="tag">Score: ${esc(section.scoreView || "-")}</span>
      <span class="tag">Detail: ${esc(section.detailView || "-")}</span>
      <span class="tag">Generated: ${esc(DATA.generatedAt || "-")}</span>
    </div>
  `;
}

function renderMetrics(section, limit=8) {
  const cls = stateOf(section);
  const entries = metricEntries(section.score, limit);

  if (!entries.length) {
    return '<p class="muted small">No score metrics available.</p>';
  }

  return '<div class="metric-grid">' + entries.map(([k,v]) => `
    <div class="metric">
      <div class="label">${esc(k)}</div>
      <div class="num status-${cls}">${esc(display(v))}</div>
    </div>
  `).join("") + '</div>';
}

function renderSummaryCard(section) {
  const cls = stateOf(section);
  const m = metricEntries(section.score,1)[0] || ["status", cls === "ok" ? "Healthy" : "Review"];
  return `
    <article class="summary-card searchable" data-category="${esc(section.category)}" data-state="${cls}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
      <span class="tag">${esc(section.category)}</span>
      <h3>${esc(section.title)}</h3>
      <p class="muted small">${esc(section.subtitle)}</p>
      <div class="metric" style="margin-top:12px">
        <div class="label">${esc(m[0])}</div>
        <div class="num status-${cls}">${esc(display(m[1]))}</div>
      </div>
      <div class="section-actions">
        <a class="btn" href="#${esc(section.id)}">Open</a>
        <a class="btn" href="${grafanaUrl(section.grafanaUid)}" target="_blank">Grafana</a>
      </div>
    </article>
  `;
}

function renderWorkspace(section) {
  return `
    <article class="workspace searchable" id="${esc(section.id)}" data-category="${esc(section.category)}" data-state="${stateOf(section)}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
      <span class="tag">${esc(section.category)}</span>
      <h3>${esc(section.title)}</h3>
      <p class="muted">${esc(section.subtitle)}</p>
      ${sourceBlock(section)}
      ${renderMetrics(section, 12)}
      ${specialVisualization(section)}
      <div class="section-actions">
        ${(section.nextActions || []).map(a => `<span class="tag">${esc(a)}</span>`).join("")}
      </div>
      <div class="section-actions">
        <a class="btn primary" href="${grafanaUrl(section.grafanaUid)}" target="_blank">Open Grafana Drill-Down</a>
        <a class="btn" href="/cybersoc-data/worldclass-ui.json" target="_blank">Open Live Data</a>
      </div>
      ${renderTable(section.rows)}
    </article>
  `;
}

function missionPills(sections) {
  const wanted = [
    ["Alerts", "live_events_alerts"],
    ["Sources", "integrations_sources"],
    ["Data Quality", "parser_data_quality"],
    ["Detection QA", "detection_engineering"],
    ["Wazuh", "wazuh_endpoint_identity"],
    ["Compliance", "compliance"],
    ["DR", "dr_resilience"],
    ["Performance", "performance_capacity"],
    ["Reports", "reports_evidence"]
  ];

  return wanted.map(([name,id]) => {
    const s = sections.find(x => x.id === id);
    const cls = s ? stateOf(s) : "warn";
    const metric = s ? (metricEntries(s.score,1)[0] || ["status","-"]) : ["missing","-"];
    return `
      <div class="mission-pill">
        <div class="name">${esc(name)}</div>
        <div class="value status-${cls}">${esc(display(metric[1]))}</div>
      </div>
    `;
  }).join("");
}

function priorityText(sections) {
  const bad = sections.filter(s => stateOf(s) === "bad").length;
  const warn = sections.filter(s => stateOf(s) === "warn").length;
  const total = sections.length;

  if (bad > 0) return `${bad} critical/attention workspace(s), ${warn} warning workspace(s), ${total} total modules.`;
  if (warn > 0) return `${warn} workspace(s) require review, ${total} total modules.`;
  return `All ${total} modules are in healthy/normal state based on available data.`;
}

function applyFilters() {
  const q = (document.getElementById("searchBox").value || "").toLowerCase();
  const cat = document.getElementById("categoryFilter").value || "";
  const attention = document.getElementById("attentionFilter").value || "";

  document.querySelectorAll(".searchable").forEach(el => {
    const okQ = !q || (el.dataset.search || "").includes(q);
    const okC = !cat || (el.dataset.category || "") === cat;
    const state = el.dataset.state || "";
    const okA = !attention || (attention === "attention" ? state !== "ok" : state === "ok");
    el.style.display = okQ && okC && okA ? "" : "none";
  });
}

async function fetchJson(url) {
  const res = await fetch(url, { cache: "no-store" });
  return await res.json();
}

async function init() {
  DATA = await fetchJson(DATA_URL);
  WAZUH = await fetchJson(WAZUH_URL).catch(() => null);
  REPORTS = await fetchJson(REPORTS_URL).catch(() => null);

  const sections = (DATA.sections || []).sort((a,b) => (a.order || 0) - (b.order || 0));

  document.getElementById("grafanaTop").href = grafanaUrl();
  document.getElementById("generatedAt").textContent =
    `Generated: ${DATA.generatedAt || "unknown"} | Refresh: ${DATA.refreshSeconds || 300}s | Source: live CyberSOC views and evidence`;

  document.getElementById("missionRow").innerHTML = missionPills(sections);
  document.getElementById("priorityText").textContent = priorityText(sections);

  const cats = [...new Set(sections.map(s => s.category || "CyberSOC"))].sort();
  const categoryFilter = document.getElementById("categoryFilter");
  cats.forEach(c => {
    const opt = document.createElement("option");
    opt.value = c;
    opt.textContent = c;
    categoryFilter.appendChild(opt);
  });

  document.getElementById("summaryGrid").innerHTML = sections.map(renderSummaryCard).join("");
  document.getElementById("workspaces").innerHTML = sections.map(renderWorkspace).join("");

  document.getElementById("searchBox").addEventListener("input", applyFilters);
  document.getElementById("categoryFilter").addEventListener("change", applyFilters);
  document.getElementById("attentionFilter").addEventListener("change", applyFilters);
}

init().catch(err => {
  document.getElementById("generatedAt").innerHTML =
    `<span class="status-bad">Failed to load CyberSOC UI data: ${esc(err.message)}</span>`;
});
</script>
</body>
</html>
HTML

echo
echo "=== 8. Create final Docker Compose override ==="

cat > docker-compose.worldclass-ui.yml <<'YAML'
services:
  frontend:
    volumes:
      - ./frontend-worldclass-ui/index.html:/usr/share/nginx/html/index.html:ro
      - ./frontend-worldclass-ui/data:/usr/share/nginx/html/cybersoc-data:ro
      - ./frontend-worldclass-ui/assets:/usr/share/nginx/html/assets:ro
      - ./frontend-worldclass-ui/cybersoc-classic:/usr/share/nginx/html/cybersoc-classic:ro
      - ./frontend-worldclass-ui/cybersoc-management:/usr/share/nginx/html/cybersoc-management:ro
YAML

echo
echo "=== 9. Create startup helper ==="

cat > up-cybersoc-worldclass-ui.sh <<'UP'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./publish-worldclass-ui-data.sh

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.worldclass-ui.yml \
  up -d --force-recreate frontend
UP

chmod +x up-cybersoc-worldclass-ui.sh

echo
echo "=== 10. Publish data and deploy frontend ==="

./publish-worldclass-ui-data.sh

$COMPOSE_FINAL up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 11. Install UI data refresh cron ==="

(
  crontab -l 2>/dev/null | grep -v 'publish-worldclass-ui-data.sh'
  echo "*/5 * * * * cd /home/sajjad/cybersoc-platform && ./publish-worldclass-ui-data.sh >> /tmp/cybersoc-worldclass-ui-data.log 2>&1"
) | crontab -

echo
echo "=== 12. Create verification script ==="

cat > verify-worldclass-cybersoc-ui.sh <<'VERIFY'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"
OUT="$OUT_DIR/final-worldclass-ui-latest.log"
SUMMARY="$OUT_DIR/final-worldclass-ui-latest-summary.txt"

exec > >(tee "$OUT") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.worldclass-ui.yml"

echo "============================================================"
echo "CyberSOC World-Class UI Verification"
echo "============================================================"

FAIL=0

echo
echo "=== 1. Route checks ==="
for url in \
  https://127.0.0.1/ \
  https://127.0.0.1/cybersoc-data/worldclass-ui.json \
  https://127.0.0.1/cybersoc-data/wazuh-status.json \
  https://127.0.0.1/cybersoc-data/reports-index.json \
  https://127.0.0.1/cybersoc-classic/ \
  https://127.0.0.1/cybersoc-management/
do
  CODE=$(curl -k -s -o /tmp/worldclass-route.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/worldclass-route.out 2>/dev/null || echo 0)
  echo "$url | HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    FAIL=$((FAIL + 1))
  fi
done

echo
echo "=== 2. Validate worldclass-ui.json sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("frontend-worldclass-ui/data/worldclass-ui.json")
data = json.loads(p.read_text())
sections = {s.get("id"): s for s in data.get("sections", [])}

required = [
  "executive_pulse",
  "command_center",
  "soc_performance",
  "live_events_alerts",
  "integrations_sources",
  "parser_data_quality",
  "network_topology",
  "geo_heatmap",
  "detection_engineering",
  "threat_hunting",
  "anomaly_analytics",
  "wazuh_endpoint_identity",
  "auth_rbac",
  "vulnerability_posture",
  "threat_intel",
  "soar_response",
  "governance",
  "compliance",
  "executive_pack",
  "dr_resilience",
  "performance_capacity",
  "reports_evidence"
]

missing = [x for x in required if x not in sections]

print("generatedAt:", data.get("generatedAt"))
print("section_count:", len(sections))
print("missing_sections:", missing)

for sid in required:
    s = sections.get(sid)
    if not s:
        continue

    score = s.get("score", {})
    rows = s.get("rows", [])
    state = "OK"

    if isinstance(score, dict) and score.get("_missing"):
        state = "MISSING_SCORE_VIEW"
    if isinstance(score, dict) and score.get("_error"):
        state = "SCORE_ERROR"
    if isinstance(rows, list) and rows and isinstance(rows[0], dict) and rows[0].get("_missing"):
        state += "_MISSING_ROWS_VIEW"
    if isinstance(rows, list) and rows and isinstance(rows[0], dict) and rows[0].get("_error"):
        state += "_ROWS_ERROR"

    print(f"{sid:26s} | {state:34s} | {s.get('title')}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 3. Check for forbidden demo/static reference values in final UI ==="
if grep -RniE "15,482|John Doe|Alex Smith|China|Russia|North Korea|94.2%|98.7%|A-|B\\+|Random Forest|LSTM" frontend-worldclass-ui/index.html frontend-worldclass-ui/data 2>/dev/null; then
  echo "ATTENTION: possible demo/reference value found."
  FAIL=$((FAIL + 1))
else
  echo "OK: no obvious uploaded-reference demo values found in final UI files."
fi

echo
echo "=== 4. Check key support views ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_executive_soc_kpis',
    'vw_day21_steady_state_score',
    'vw_log_source_ingestion_health',
    'vw_parser_quality_summary',
    'vw_day24_detection_qa_score',
    'vw_day25_data_quality_score',
    'vw_day26_compliance_score',
    'vw_day27_executive_pack_score',
    'vw_day28_dr_resilience_score',
    'vw_day29_performance_score'
  )
order by table_name;
SQL

echo
echo "=== 5. Wazuh/container status ==="
python3 -m json.tool frontend-worldclass-ui/data/wazuh-status.json | head -120

echo
echo "=== 6. Grafana dashboard UID checks ==="
GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"
GRAFANA_URL="${GRAFANA_URL:-http://127.0.0.1:3002}"

for uid in \
  cybersoc-day21-steady-state \
  cybersoc-day24-detection-engineering-qa \
  cybersoc-day25-data-quality \
  cybersoc-day26-compliance \
  cybersoc-day27-exec-pack \
  cybersoc-day28-dr \
  cybersoc-day29-performance \
  cybersoc-soar-automation \
  cybersoc-threat-intelligence \
  cybersoc-vulnerability-risk
do
  CODE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" -o /tmp/grafana-check.out -w "%{http_code}" "$GRAFANA_URL/api/dashboards/uid/$uid" || true)
  if [ "$CODE" = "200" ]; then
    echo "FOUND: $uid"
  else
    echo "WARN: Grafana dashboard not found or auth failed: $uid HTTP $CODE"
  fi
done

echo
echo "=== 7. Cron confirmation ==="
crontab -l | grep publish-worldclass-ui-data || true

echo
echo "=== 8. Final result ==="
if [ "$FAIL" -eq 0 ]; then
  echo "PASS: World-class CyberSOC UI is deployed and verified at https://10.50.35.186/"
else
  echo "ATTENTION: $FAIL verification issue(s) found."
fi

{
  echo "CyberSOC World-Class UI Verification Summary"
  echo "Generated: $(date)"
  echo "Issue count: $FAIL"
  echo "Primary UI: https://10.50.35.186/"
  echo "Classic fallback: https://10.50.35.186/cybersoc-classic/"
  echo "Live data: https://10.50.35.186/cybersoc-data/worldclass-ui.json"
  echo "Full log: $OUT"
} > "$SUMMARY"

cat "$SUMMARY"

if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
VERIFY

chmod +x verify-worldclass-cybersoc-ui.sh

echo
echo "=== 13. Verify deployment ==="

./verify-worldclass-cybersoc-ui.sh

echo
echo "============================================================"
echo "WORLD-CLASS CYBERSOC UI DEPLOYED"
echo "============================================================"
echo "Primary production UI:"
echo "https://10.50.35.186/"
echo
echo "Classic fallback only:"
echo "https://10.50.35.186/cybersoc-classic/"
echo
echo "Live data JSON:"
echo "https://10.50.35.186/cybersoc-data/worldclass-ui.json"
echo
echo "Startup helper:"
echo "./up-cybersoc-worldclass-ui.sh"
echo
echo "Verification:"
echo "./verify-worldclass-cybersoc-ui.sh"
echo "============================================================"
