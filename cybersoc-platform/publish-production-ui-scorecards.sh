#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

mkdir -p frontend-ui-extensions/cybersoc-data

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "Publishing CyberSOC production UI scorecards..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL' >/tmp/cybersoc-ui-helper-functions.out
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

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > frontend-ui-extensions/cybersoc-data/scorecards.json
select jsonb_pretty(
  jsonb_build_object(
    'generated_at', now(),
    'product', 'CyberSOC',
    'ui_bundle', 'production_main_ui_day1_day29',
    'message', 'All CyberSOC Day 1-29 operational, detection, incident, enrichment, endpoint, vulnerability, threat intelligence, SOAR, governance, compliance, DR, performance, and executive components are published for frontend UI consumption.',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id','core_command_center',
        'order',1,
        'title','Core Command Center and Operational Telemetry',
        'module','Command Center',
        'grafana_title','CyberSOC Executive Overview',
        'grafana_uid','cybersoc-executive-overview',
        'score_view','vw_executive_soc_kpis',
        'score',cybersoc_ui_view_one('vw_executive_soc_kpis'),
        'rows_view','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',20)
      ),

      jsonb_build_object(
        'id','live_events_alerts',
        'order',2,
        'title','Live Events and Alerts',
        'module','Alerts',
        'grafana_title','CyberSOC Live Events and Alerts',
        'grafana_uid','cybersoc-live-events-alerts',
        'score_view','vw_day21_steady_state_score',
        'score',cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'rows_view','vw_alert_noise_summary',
        'rows',cybersoc_ui_view_rows('vw_alert_noise_summary',30)
      ),

      jsonb_build_object(
        'id','integrations',
        'order',3,
        'title','Integration Health and Log Source Register',
        'module','Integrations',
        'grafana_title','CyberSOC Integration Health',
        'grafana_uid','cybersoc-integration-health',
        'score_view','vw_log_source_ingestion_health',
        'score',jsonb_build_object(
          'registered_sources', (select count(*) from log_source_register),
          'active_sources', coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status='active'),0),
          'stale_or_no_event_sources', coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status in ('stale','no_events')),0)
        ),
        'rows_view','vw_log_source_ingestion_health',
        'rows',cybersoc_ui_view_rows('vw_log_source_ingestion_health',30)
      ),

      jsonb_build_object(
        'id','parser_quality',
        'order',9,
        'title','Day 9 Parser Quality and Source Enrichment',
        'module','Parser Quality',
        'grafana_title','CyberSOC Parser Quality and Source Enrichment',
        'grafana_uid','cybersoc-parser-quality',
        'score_view','vw_parser_quality_summary',
        'score',jsonb_build_object(
          'parser_rows', jsonb_array_length(cybersoc_ui_view_rows('vw_parser_quality_summary',200)),
          'events_24h', coalesce((select sum(events_24h) from vw_parser_quality_summary),0),
          'avg_quality', coalesce((select round(avg(avg_parser_quality)::numeric,2) from vw_parser_quality_summary),0)
        ),
        'rows_view','vw_parser_quality_summary',
        'rows',cybersoc_ui_view_rows('vw_parser_quality_summary',30)
      ),

      jsonb_build_object(
        'id','endpoint_visibility',
        'order',10,
        'title','Endpoint Visibility and AD Monitoring',
        'module','Endpoint / AD',
        'grafana_title','CyberSOC Endpoint Visibility and AD Monitoring',
        'grafana_uid','cybersoc-endpoint-visibility',
        'score_view','vw_endpoint_visibility',
        'score',jsonb_build_object(
          'endpoint_rows', jsonb_array_length(cybersoc_ui_view_rows('vw_endpoint_visibility',200)),
          'identity_events_24h', coalesce((select sum(events_24h) from vw_identity_event_summary),0)
        ),
        'rows_view','vw_endpoint_visibility',
        'rows',cybersoc_ui_view_rows('vw_endpoint_visibility',30)
      ),

      jsonb_build_object(
        'id','identity_threat',
        'order',11,
        'title','Identity Threat Monitoring',
        'module','Identity Threat',
        'grafana_title','CyberSOC Identity Threat Monitoring',
        'grafana_uid','cybersoc-identity-threat',
        'score_view','vw_identity_event_summary',
        'score',cybersoc_ui_view_one('vw_identity_event_summary'),
        'rows_view','vw_identity_alert_summary',
        'rows',cybersoc_ui_view_rows('vw_identity_alert_summary',30)
      ),

      jsonb_build_object(
        'id','vulnerability',
        'order',12,
        'title','Vulnerability and Exposure Risk',
        'module','Vulnerability',
        'grafana_title','CyberSOC Vulnerability and Exposure Risk',
        'grafana_uid','cybersoc-vulnerability-risk',
        'score_view','vw_vulnerability_kpis',
        'score',cybersoc_ui_view_one('vw_vulnerability_kpis'),
        'rows_view','vw_critical_vulnerability_queue',
        'rows',cybersoc_ui_view_rows('vw_critical_vulnerability_queue',30)
      ),

      jsonb_build_object(
        'id','threat_intel',
        'order',13,
        'title','Threat Intelligence and IOC Lifecycle',
        'module','Threat Intel',
        'grafana_title','CyberSOC Threat Intelligence and IOC Lifecycle',
        'grafana_uid','cybersoc-threat-intelligence',
        'score_view','vw_ti_kpis',
        'score',cybersoc_ui_view_one('vw_ti_kpis'),
        'rows_view','vw_ioc_match_summary',
        'rows',cybersoc_ui_view_rows('vw_ioc_match_summary',30)
      ),

      jsonb_build_object(
        'id','soar',
        'order',14,
        'title','SOAR Automation and Export-Only Containment',
        'module','SOAR',
        'grafana_title','CyberSOC SOAR Automation and Containment',
        'grafana_uid','cybersoc-soar-automation',
        'score_view','vw_soar_kpis',
        'score',cybersoc_ui_view_one('vw_soar_kpis'),
        'rows_view','vw_soar_recommendation_queue',
        'rows',cybersoc_ui_view_rows('vw_soar_recommendation_queue',30)
      ),

      jsonb_build_object(
        'id','executive_maturity',
        'order',15,
        'title','Executive KPI and SOC Maturity Scorecard',
        'module','Executive',
        'grafana_title','CyberSOC Executive KPI and Maturity Scorecard',
        'grafana_uid','cybersoc-executive-scorecard',
        'score_view','vw_executive_soc_kpis',
        'score',cybersoc_ui_view_one('vw_executive_soc_kpis'),
        'rows_view','vw_soc_maturity_scorecard',
        'rows',cybersoc_ui_view_rows('vw_soc_maturity_scorecard',30)
      ),

      jsonb_build_object(
        'id','production_readiness',
        'order',16,
        'title','Production Readiness and Go-Live Acceptance',
        'module','Production Readiness',
        'grafana_title','CyberSOC Production Readiness',
        'grafana_uid','cybersoc-production-readiness',
        'score_view','vw_go_live_acceptance_detail',
        'score',jsonb_build_object(
          'acceptance_items', jsonb_array_length(cybersoc_ui_view_rows('vw_go_live_acceptance_detail',200)),
          'pending_items', coalesce((select count(*) from vw_go_live_acceptance_detail where readiness_status <> 'accepted'),0)
        ),
        'rows_view','vw_go_live_acceptance_detail',
        'rows',cybersoc_ui_view_rows('vw_go_live_acceptance_detail',30)
      ),

      jsonb_build_object(
        'id','production_onboarding',
        'order',17,
        'title','Production Onboarding and Go-Live Readiness',
        'module','Production Onboarding',
        'grafana_title','CyberSOC Production Onboarding and Go-Live Readiness',
        'grafana_uid','cybersoc-production-onboarding',
        'score_view','vw_day17_go_live_score',
        'score',cybersoc_ui_view_one('vw_day17_go_live_score'),
        'rows_view','vw_production_onboarding_queue',
        'rows',cybersoc_ui_view_rows('vw_production_onboarding_queue',30)
      ),

      jsonb_build_object(
        'id','pilot_onboarding',
        'order',18,
        'title','Pilot Onboarding - Real Sources and Agents',
        'module','Pilot Onboarding',
        'grafana_title','CyberSOC Pilot Onboarding - Real Sources and Agents',
        'grafana_uid','cybersoc-pilot-onboarding',
        'score_view','vw_pilot_onboarding_summary',
        'score',jsonb_build_object(
          'pilot_rows', jsonb_array_length(cybersoc_ui_view_rows('vw_pilot_onboarding_detail',200)),
          'validated_or_completed', coalesce((select count(*) from vw_pilot_onboarding_detail where pilot_status in ('validated','completed')),0)
        ),
        'rows_view','vw_pilot_onboarding_detail',
        'rows',cybersoc_ui_view_rows('vw_pilot_onboarding_detail',30)
      ),

      jsonb_build_object(
        'id','alert_tuning',
        'order',19,
        'title','Alert Tuning and Operational Acceptance',
        'module','Alert Tuning',
        'grafana_title','CyberSOC Alert Tuning and Operational Acceptance',
        'grafana_uid','cybersoc-alert-tuning',
        'score_view','vw_day19_tuning_kpis',
        'score',cybersoc_ui_view_one('vw_day19_tuning_kpis'),
        'rows_view','vw_tuning_candidate_queue',
        'rows',cybersoc_ui_view_rows('vw_tuning_candidate_queue',30)
      ),

      jsonb_build_object(
        'id','go_live_handover',
        'order',20,
        'title','Day 20 Go-Live Handover and SOC Operations',
        'module','Go-Live',
        'grafana_title','CyberSOC Day 20 Go-Live Handover and SOC Operations',
        'grafana_uid','cybersoc-day20-go-live-handover',
        'score_view','vw_day20_go_live_score',
        'score',cybersoc_ui_view_one('vw_day20_go_live_score'),
        'rows_view','vw_recent_shift_handover',
        'rows',cybersoc_ui_view_rows('vw_recent_shift_handover',30)
      ),

      jsonb_build_object(
        'id','steady_state',
        'order',21,
        'title','Day 21 Steady-State SOC Operations',
        'module','Steady-State',
        'grafana_title','CyberSOC Day 21 Steady-State SOC Operations',
        'grafana_uid','cybersoc-day21-steady-state',
        'score_view','vw_day21_steady_state_score',
        'score',cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'rows_view','vw_sla_monitoring_queue',
        'rows',cybersoc_ui_view_rows('vw_sla_monitoring_queue',30)
      ),

      jsonb_build_object(
        'id','governance',
        'order',22,
        'title','Phase 22 Governance, Audit Evidence, and Signoffs',
        'module','Governance',
        'grafana_title','CyberSOC Phase 22 Governance, Audit Evidence, and Signoffs',
        'grafana_uid','cybersoc-phase22-governance',
        'score_view','vw_phase22_governance_score',
        'score',cybersoc_ui_view_one('vw_phase22_governance_score'),
        'rows_view','vw_management_signoff_queue',
        'rows',cybersoc_ui_view_rows('vw_management_signoff_queue',30)
      ),

      jsonb_build_object(
        'id','rollout',
        'order',23,
        'title','Day 23 Source Expansion and Endpoint Rollout',
        'module','Rollout',
        'grafana_title','CyberSOC Day 23 Source Expansion and Endpoint Rollout',
        'grafana_uid','cybersoc-day23-source-expansion-rollout',
        'score_view','vw_day23_rollout_score',
        'score',cybersoc_ui_view_one('vw_day23_rollout_score'),
        'rows_view','vw_rollout_wave_status',
        'rows',cybersoc_ui_view_rows('vw_rollout_wave_status',30)
      ),

      jsonb_build_object(
        'id','detection_qa',
        'order',24,
        'title','Day 24 Detection Engineering QA and MITRE Coverage',
        'module','Detection QA',
        'grafana_title','CyberSOC Day 24 Detection Engineering QA and MITRE Coverage',
        'grafana_uid','cybersoc-day24-detection-engineering-qa',
        'score_view','vw_day24_detection_qa_score',
        'score',cybersoc_ui_view_one('vw_day24_detection_qa_score'),
        'rows_view','vw_detection_qa_latest_results',
        'rows',cybersoc_ui_view_rows('vw_detection_qa_latest_results',30)
      ),

      jsonb_build_object(
        'id','data_quality',
        'order',25,
        'title','Day 25 Data Quality and Parser Hardening',
        'module','Data Quality',
        'grafana_title','CyberSOC Day 25 Data Quality and Parser Hardening',
        'grafana_uid','cybersoc-day25-data-quality',
        'score_view','vw_day25_data_quality_score',
        'score',cybersoc_ui_view_one('vw_day25_data_quality_score'),
        'rows_view','vw_data_quality_by_source',
        'rows',cybersoc_ui_view_rows('vw_data_quality_by_source',30)
      ),

      jsonb_build_object(
        'id','compliance',
        'order',26,
        'title','Day 26 Compliance Evidence and Regulator Reporting',
        'module','Compliance',
        'grafana_title','CyberSOC Day 26 Compliance Evidence and Regulator Reporting',
        'grafana_uid','cybersoc-day26-compliance',
        'score_view','vw_day26_compliance_score',
        'score',cybersoc_ui_view_one('vw_day26_compliance_score'),
        'rows_view','vw_compliance_gap_queue',
        'rows',cybersoc_ui_view_rows('vw_compliance_gap_queue',30)
      ),

      jsonb_build_object(
        'id','executive_pack',
        'order',27,
        'title','Day 27 Executive Management Pack and SLA Scorecards',
        'module','Executive Pack',
        'grafana_title','CyberSOC Day 27 Executive Management Pack and SLA Scorecards',
        'grafana_uid','cybersoc-day27-exec-pack',
        'score_view','vw_day27_executive_pack_score',
        'score',cybersoc_ui_view_one('vw_day27_executive_pack_score'),
        'rows_view','vw_management_decision_queue',
        'rows',cybersoc_ui_view_rows('vw_management_decision_queue',30)
      ),

      jsonb_build_object(
        'id','dr_resilience',
        'order',28,
        'title','Day 28 Backup Restore Drill and DR Resilience',
        'module','DR Resilience',
        'grafana_title','CyberSOC Day 28 Backup Restore Drill and DR Resilience',
        'grafana_uid','cybersoc-day28-dr',
        'score_view','vw_day28_dr_resilience_score',
        'score',cybersoc_ui_view_one('vw_day28_dr_resilience_score'),
        'rows_view','vw_dr_action_queue',
        'rows',cybersoc_ui_view_rows('vw_dr_action_queue',30)
      ),

      jsonb_build_object(
        'id','performance',
        'order',29,
        'title','Day 29 Performance, Retention, and Capacity',
        'module','Performance',
        'grafana_title','CyberSOC Day 29 Performance, Retention, and Capacity',
        'grafana_uid','cybersoc-day29-performance',
        'score_view','vw_day29_performance_score',
        'score',cybersoc_ui_view_one('vw_day29_performance_score'),
        'rows_view','vw_performance_action_queue',
        'rows',cybersoc_ui_view_rows('vw_performance_action_queue',30)
      )
    )
  )
);
SQL

python3 -m json.tool frontend-ui-extensions/cybersoc-data/scorecards.json >/tmp/cybersoc-scorecards-valid.json
mv /tmp/cybersoc-scorecards-valid.json frontend-ui-extensions/cybersoc-data/scorecards.json

echo "Published frontend scorecards:"
ls -lh frontend-ui-extensions/cybersoc-data/scorecards.json
