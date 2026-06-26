#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

mkdir -p frontend-final-ui/cybersoc-data

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "Publishing final CyberSOC UI data..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL' >/tmp/cybersoc-final-ui-functions.out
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
SQL

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > frontend-final-ui/cybersoc-data/final-ui.json
select jsonb_pretty(
  jsonb_build_object(
    'generated_at', now(),
    'product', 'CyberSOC',
    'ui_mode', 'final_unified_production_ui',
    'refresh_seconds', 300,
    'truth_statement', 'This UI is powered by PostgreSQL operational views, Grafana dashboards, evidence tables, and automation outputs. Empty or missing panels are shown explicitly instead of being hidden.',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id','command_center',
        'order',1,
        'category','Core SOC',
        'title','Command Center and Operational Pulse',
        'description','SOC telemetry, active alerts, integration health, source health, and executive pulse.',
        'grafana_uid','cybersoc-executive-overview',
        'score_view','vw_executive_soc_kpis',
        'score',cybersoc_ui_view_one('vw_executive_soc_kpis'),
        'detail_view','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',30),
        'actions',jsonb_build_array('Review stale sources','Validate active sources','Open Grafana executive overview')
      ),

      jsonb_build_object(
        'id','live_alerts',
        'order',2,
        'category','Core SOC',
        'title','Live Events, Alerts, and Incident Review',
        'description','Recent event pressure, alert volume, high severity alerts, and open incidents.',
        'grafana_uid','cybersoc-live-events-alerts',
        'score_view','vw_day21_steady_state_score',
        'score',cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'detail_view','vw_sla_monitoring_queue',
        'rows',cybersoc_ui_view_rows('vw_sla_monitoring_queue',30),
        'actions',jsonb_build_array('Review critical/high alerts','Escalate incidents','Generate shift handover')
      ),

      jsonb_build_object(
        'id','integrations',
        'order',3,
        'category','Core SOC',
        'title','Integrations and Log Source Health',
        'description','Registered integrations, log sources, ingestion status, parser status, and last seen events.',
        'grafana_uid','cybersoc-integration-health',
        'score_view','vw_log_source_ingestion_health',
        'score',jsonb_build_object(
          'registered_sources',(select count(*) from log_source_register),
          'active_sources',coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status='active'),0),
          'stale_or_no_event_sources',coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status in ('stale','no_events')),0)
        ),
        'detail_view','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',30),
        'actions',jsonb_build_array('Confirm syslog forwarding','Review onboarding status','Update source register')
      ),

      jsonb_build_object(
        'id','parser_quality',
        'order',9,
        'category','Data Pipeline',
        'title','Parser Quality and Source Enrichment',
        'description','Fortinet, WAF, identity, endpoint, and generic parser enrichment status.',
        'grafana_uid','cybersoc-parser-quality',
        'score_view','vw_parser_quality_summary',
        'score',jsonb_build_object(
          'parser_rows',jsonb_array_length(cybersoc_ui_view_rows('vw_parser_quality_summary',200)),
          'events_24h',coalesce((select sum(events_24h) from vw_parser_quality_summary),0),
          'avg_quality',coalesce((select round(avg(avg_parser_quality)::numeric,2) from vw_parser_quality_summary),0)
        ),
        'detail_view','vw_parser_quality_summary',
        'rows',cybersoc_ui_view_rows('vw_parser_quality_summary',30),
        'actions',jsonb_build_array('Run parser self-test','Review parser hardening queue','Validate field coverage')
      ),

      jsonb_build_object(
        'id','endpoint_identity',
        'order',10,
        'category','Endpoint and Identity',
        'title','Endpoint Visibility and Identity Threat Monitoring',
        'description','Wazuh endpoint rollout, AD identity events, failed logons, privileged changes, and identity alerts.',
        'grafana_uid','cybersoc-endpoint-visibility',
        'score_view','vw_endpoint_visibility',
        'score',jsonb_build_object(
          'endpoint_rows',jsonb_array_length(cybersoc_ui_view_rows('vw_endpoint_visibility',200)),
          'identity_events_24h',coalesce((select sum(events_24h) from vw_identity_event_summary),0)
        ),
        'detail_view','vw_endpoint_visibility',
        'rows',cybersoc_ui_view_rows('vw_endpoint_visibility',30),
        'actions',jsonb_build_array('Review endpoint onboarding','Run Wazuh pilot check','Review identity alerts')
      ),

      jsonb_build_object(
        'id','vulnerability',
        'order',12,
        'category','Risk Management',
        'title','Vulnerability and Exposure Risk',
        'description','Vulnerability KPIs, critical vulnerability queue, remediation SLA status, and exposure management.',
        'grafana_uid','cybersoc-vulnerability-risk',
        'score_view','vw_vulnerability_kpis',
        'score',cybersoc_ui_view_one('vw_vulnerability_kpis'),
        'detail_view','vw_critical_vulnerability_queue',
        'rows',cybersoc_ui_view_rows('vw_critical_vulnerability_queue',30),
        'actions',jsonb_build_array('Import scanner data','Review critical queue','Track remediation SLA')
      ),

      jsonb_build_object(
        'id','threat_intelligence',
        'order',13,
        'category','Threat Intelligence',
        'title','Threat Intelligence and IOC Lifecycle',
        'description','IOC inventory, matching, alerting, source health, and blocklist workflow.',
        'grafana_uid','cybersoc-threat-intelligence',
        'score_view','vw_ti_kpis',
        'score',cybersoc_ui_view_one('vw_ti_kpis'),
        'detail_view','vw_ioc_match_summary',
        'rows',cybersoc_ui_view_rows('vw_ioc_match_summary',30),
        'actions',jsonb_build_array('Import IOC CSV','Run MISP pull if configured','Review block requests')
      ),

      jsonb_build_object(
        'id','soar',
        'order',14,
        'category','Response',
        'title','SOAR Automation and Export-Only Containment',
        'description','SOAR recommendations, approval queue, export-only containment, and audit trail.',
        'grafana_uid','cybersoc-soar-automation',
        'score_view','vw_soar_kpis',
        'score',cybersoc_ui_view_one('vw_soar_kpis'),
        'detail_view','vw_soar_recommendation_queue',
        'rows',cybersoc_ui_view_rows('vw_soar_recommendation_queue',30),
        'actions',jsonb_build_array('Review recommendations','Approve export only','Generate containment exports')
      ),

      jsonb_build_object(
        'id','executive_maturity',
        'order',15,
        'category','Executive',
        'title','Executive KPI and SOC Maturity Scorecard',
        'description','Executive KPIs, SOC maturity, compliance status, management actions, and top risks.',
        'grafana_uid','cybersoc-executive-scorecard',
        'score_view','vw_executive_soc_kpis',
        'score',cybersoc_ui_view_one('vw_executive_soc_kpis'),
        'detail_view','vw_soc_maturity_scorecard',
        'rows',cybersoc_ui_view_rows('vw_soc_maturity_scorecard',30),
        'actions',jsonb_build_array('Generate weekly executive report','Review maturity gaps','Update risk register')
      ),

      jsonb_build_object(
        'id','production_go_live',
        'order',20,
        'category','Production',
        'title','Go-Live Handover and SOC Operations',
        'description','Shift checklist, handover, go-live package, operational acceptance, and SOC analyst procedure.',
        'grafana_uid','cybersoc-day20-go-live-handover',
        'score_view','vw_day20_go_live_score',
        'score',cybersoc_ui_view_one('vw_day20_go_live_score'),
        'detail_view','vw_go_live_package_detail',
        'rows',cybersoc_ui_view_rows('vw_go_live_package_detail',30),
        'actions',jsonb_build_array('Generate handover','Generate go-live package','Collect signoff')
      ),

      jsonb_build_object(
        'id','steady_state',
        'order',21,
        'category','Production',
        'title','Steady-State SOC Operations',
        'description','Daily KPI snapshots, SLA monitoring, daily operations log, and continuous improvement queue.',
        'grafana_uid','cybersoc-day21-steady-state',
        'score_view','vw_day21_steady_state_score',
        'score',cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'detail_view','vw_sla_monitoring_queue',
        'rows',cybersoc_ui_view_rows('vw_sla_monitoring_queue',30),
        'actions',jsonb_build_array('Review SLA queue','Generate steady-state report','Update improvement queue')
      ),

      jsonb_build_object(
        'id','governance',
        'order',22,
        'category','Governance',
        'title','Governance, Audit Evidence, and Management Signoffs',
        'description','Governance cadence, meetings, actions, exceptions, audit evidence, and management signoffs.',
        'grafana_uid','cybersoc-phase22-governance',
        'score_view','vw_phase22_governance_score',
        'score',cybersoc_ui_view_one('vw_phase22_governance_score'),
        'detail_view','vw_management_signoff_queue',
        'rows',cybersoc_ui_view_rows('vw_management_signoff_queue',30),
        'actions',jsonb_build_array('Generate governance meeting report','Collect audit evidence','Close signoff gaps')
      ),

      jsonb_build_object(
        'id','rollout',
        'order',23,
        'category','Rollout',
        'title','Source Expansion and Endpoint Rollout',
        'description','Wave-based onboarding for sources, endpoints, applications, scanners, and TI feeds.',
        'grafana_uid','cybersoc-day23-source-expansion-rollout',
        'score_view','vw_day23_rollout_score',
        'score',cybersoc_ui_view_one('vw_day23_rollout_score'),
        'detail_view','vw_rollout_wave_status',
        'rows',cybersoc_ui_view_rows('vw_rollout_wave_status',30),
        'actions',jsonb_build_array('Import rollout CSV','Validate wave','Collect rollout evidence')
      ),

      jsonb_build_object(
        'id','detection_qa',
        'order',24,
        'category','Detection Engineering',
        'title','Detection QA and MITRE Coverage',
        'description','Synthetic detection validation, MITRE mapping, failed tests, warnings, and QA findings.',
        'grafana_uid','cybersoc-day24-detection-engineering-qa',
        'score_view','vw_day24_detection_qa_score',
        'score',cybersoc_ui_view_one('vw_day24_detection_qa_score'),
        'detail_view','vw_detection_qa_latest_results',
        'rows',cybersoc_ui_view_rows('vw_detection_qa_latest_results',30),
        'actions',jsonb_build_array('Run detection QA','Update MITRE coverage','Review QA findings')
      ),

      jsonb_build_object(
        'id','data_quality',
        'order',25,
        'category','Data Quality',
        'title','Data Quality and Parser Hardening',
        'description','SIEM data quality score, normalization, parser regression, taxonomy, and hardening queue.',
        'grafana_uid','cybersoc-day25-data-quality',
        'score_view','vw_day25_data_quality_score',
        'score',cybersoc_ui_view_one('vw_day25_data_quality_score'),
        'detail_view','vw_data_quality_by_source',
        'rows',cybersoc_ui_view_rows('vw_data_quality_by_source',30),
        'actions',jsonb_build_array('Run parser regression','Generate data quality report','Review parser hardening')
      ),

      jsonb_build_object(
        'id','compliance',
        'order',26,
        'category','Compliance',
        'title','Compliance Evidence and Regulator Reporting',
        'description','Compliance controls, evidence automation, gaps, regulator-ready report, and audit readiness.',
        'grafana_uid','cybersoc-day26-compliance',
        'score_view','vw_day26_compliance_score',
        'score',cybersoc_ui_view_one('vw_day26_compliance_score'),
        'detail_view','vw_compliance_gap_queue',
        'rows',cybersoc_ui_view_rows('vw_compliance_gap_queue',30),
        'actions',jsonb_build_array('Collect compliance evidence','Generate regulator report','Close compliance gaps')
      ),

      jsonb_build_object(
        'id','executive_pack',
        'order',27,
        'category','Executive',
        'title','Executive Management Pack and SLA Scorecards',
        'description','CIO/Board briefing, executive scorecards, SLA scorecards, decisions, and follow-ups.',
        'grafana_uid','cybersoc-day27-exec-pack',
        'score_view','vw_day27_executive_pack_score',
        'score',cybersoc_ui_view_one('vw_day27_executive_pack_score'),
        'detail_view','vw_management_decision_queue',
        'rows',cybersoc_ui_view_rows('vw_management_decision_queue',30),
        'actions',jsonb_build_array('Generate management pack','Review decisions','Approve executive report')
      ),

      jsonb_build_object(
        'id','dr_resilience',
        'order',28,
        'category','Resilience',
        'title','Backup Restore Drill and DR Resilience',
        'description','Backup discovery, safe restore drill, RTO/RPO, evidence, resilience scorecard, and DR actions.',
        'grafana_uid','cybersoc-day28-dr',
        'score_view','vw_day28_dr_resilience_score',
        'score',cybersoc_ui_view_one('vw_day28_dr_resilience_score'),
        'detail_view','vw_dr_action_queue',
        'rows',cybersoc_ui_view_rows('vw_dr_action_queue',30),
        'actions',jsonb_build_array('Run restore drill','Generate DR report','Review DR actions')
      ),

      jsonb_build_object(
        'id','performance_capacity',
        'order',29,
        'category','Platform',
        'title','Performance, Retention, and Capacity',
        'description','API latency, DB optimization, retention verification, capacity forecast, and performance actions.',
        'grafana_uid','cybersoc-day29-performance',
        'score_view','vw_day29_performance_score',
        'score',cybersoc_ui_view_one('vw_day29_performance_score'),
        'detail_view','vw_performance_action_queue',
        'rows',cybersoc_ui_view_rows('vw_performance_action_queue',30),
        'actions',jsonb_build_array('Measure API latency','Verify retention','Review capacity forecast')
      )
    )
  )
);
SQL

python3 -m json.tool frontend-final-ui/cybersoc-data/final-ui.json >/tmp/final-ui-valid.json
mv /tmp/final-ui-valid.json frontend-final-ui/cybersoc-data/final-ui.json

echo "Published final UI data:"
ls -lh frontend-final-ui/cybersoc-data/final-ui.json
