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
