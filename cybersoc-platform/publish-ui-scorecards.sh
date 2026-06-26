#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

mkdir -p ui-published

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "Publishing CyberSOC UI scorecards..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL' >/tmp/cybersoc-ui-functions.out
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
SQL

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > ui-published/scorecards.json
select jsonb_pretty(
  jsonb_build_object(
    'generated_at', now(),
    'product', 'CyberSOC',
    'ui_bundle', 'day20_day29_complete_wiring',
    'frontend_message', 'CyberSOC Day 20-29 operational, governance, compliance, DR, and performance components are published for UI consumption.',
    'grafana_base_url', 'http://' || coalesce(inet_server_addr()::text, '10.50.35.186') || ':3002',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id', 'day20',
        'order', 20,
        'title', 'Day 20 Go-Live Handover and SOC Operations',
        'module', 'Go-Live Operations',
        'grafana_uid', 'cybersoc-go-live-handover',
        'score_view', 'vw_day20_go_live_score',
        'score', cybersoc_ui_view_one('vw_day20_go_live_score'),
        'rows_view', 'vw_daily_operations_summary',
        'rows', cybersoc_ui_view_rows('vw_daily_operations_summary', 20)
      ),

      jsonb_build_object(
        'id', 'day21',
        'order', 21,
        'title', 'Day 21 Steady-State SOC Operations',
        'module', 'SOC Operations',
        'grafana_uid', 'cybersoc-day21-steady-state',
        'score_view', 'vw_day21_steady_state_score',
        'score', cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'rows_view', 'vw_sla_monitoring_queue',
        'rows', cybersoc_ui_view_rows('vw_sla_monitoring_queue', 20)
      ),

      jsonb_build_object(
        'id', 'phase22',
        'order', 22,
        'title', 'Phase 22 Governance, Audit Evidence, and Signoffs',
        'module', 'Governance',
        'grafana_uid', 'cybersoc-phase22-governance',
        'score_view', 'vw_phase22_governance_score',
        'score', cybersoc_ui_view_one('vw_phase22_governance_score'),
        'rows_view', 'vw_management_signoff_queue',
        'rows', cybersoc_ui_view_rows('vw_management_signoff_queue', 20)
      ),

      jsonb_build_object(
        'id', 'day23',
        'order', 23,
        'title', 'Day 23 Source Expansion and Endpoint Rollout',
        'module', 'Rollout',
        'grafana_uid', 'cybersoc-day23-source-expansion-rollout',
        'score_view', 'vw_day23_rollout_score',
        'score', cybersoc_ui_view_one('vw_day23_rollout_score'),
        'rows_view', 'vw_rollout_wave_status',
        'rows', cybersoc_ui_view_rows('vw_rollout_wave_status', 20)
      ),

      jsonb_build_object(
        'id', 'day24',
        'order', 24,
        'title', 'Day 24 Detection Engineering QA and MITRE Coverage',
        'module', 'Detection QA',
        'grafana_uid', 'cybersoc-day24-detection-engineering-qa',
        'score_view', 'vw_day24_detection_qa_score',
        'score', cybersoc_ui_view_one('vw_day24_detection_qa_score'),
        'rows_view', 'vw_detection_qa_latest_results',
        'rows', cybersoc_ui_view_rows('vw_detection_qa_latest_results', 20)
      ),

      jsonb_build_object(
        'id', 'day25',
        'order', 25,
        'title', 'Day 25 Data Quality and Parser Hardening',
        'module', 'Data Quality',
        'grafana_uid', 'cybersoc-day25-data-quality',
        'score_view', 'vw_day25_data_quality_score',
        'score', cybersoc_ui_view_one('vw_day25_data_quality_score'),
        'rows_view', 'vw_data_quality_by_source',
        'rows', cybersoc_ui_view_rows('vw_data_quality_by_source', 30)
      ),

      jsonb_build_object(
        'id', 'day26',
        'order', 26,
        'title', 'Day 26 Compliance Evidence and Regulator Reporting',
        'module', 'Compliance',
        'grafana_uid', 'cybersoc-day26-compliance',
        'score_view', 'vw_day26_compliance_score',
        'score', cybersoc_ui_view_one('vw_day26_compliance_score'),
        'rows_view', 'vw_compliance_gap_queue',
        'rows', cybersoc_ui_view_rows('vw_compliance_gap_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day27',
        'order', 27,
        'title', 'Day 27 Executive Management Pack and SLA Scorecards',
        'module', 'Executive Pack',
        'grafana_uid', 'cybersoc-day27-exec-pack',
        'score_view', 'vw_day27_executive_pack_score',
        'score', cybersoc_ui_view_one('vw_day27_executive_pack_score'),
        'rows_view', 'vw_management_decision_queue',
        'rows', cybersoc_ui_view_rows('vw_management_decision_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day28',
        'order', 28,
        'title', 'Day 28 Backup Restore Drill and DR Resilience',
        'module', 'DR Resilience',
        'grafana_uid', 'cybersoc-day28-dr',
        'score_view', 'vw_day28_dr_resilience_score',
        'score', cybersoc_ui_view_one('vw_day28_dr_resilience_score'),
        'rows_view', 'vw_dr_action_queue',
        'rows', cybersoc_ui_view_rows('vw_dr_action_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day29',
        'order', 29,
        'title', 'Day 29 Performance, Retention, and Capacity',
        'module', 'Performance',
        'grafana_uid', 'cybersoc-day29-performance',
        'score_view', 'vw_day29_performance_score',
        'score', cybersoc_ui_view_one('vw_day29_performance_score'),
        'rows_view', 'vw_performance_action_queue',
        'rows', cybersoc_ui_view_rows('vw_performance_action_queue', 30)
      ),

      jsonb_build_object(
        'id', 'alert_tuning',
        'order', 30,
        'title', 'Alert Tuning and Operational Acceptance',
        'module', 'Alert Tuning',
        'grafana_uid', 'cybersoc-alert-tuning',
        'score_view', 'soc_alert_tuning_candidates',
        'score', jsonb_build_object(
          'candidate_rows', jsonb_array_length(cybersoc_ui_view_rows('soc_alert_tuning_candidates', 200))
        ),
        'rows_view', 'soc_alert_tuning_candidates',
        'rows', cybersoc_ui_view_rows('soc_alert_tuning_candidates', 30)
      )
    )
  )
);
SQL

python3 -m json.tool ui-published/scorecards.json >/tmp/cybersoc-ui-scorecards-valid.json
mv /tmp/cybersoc-ui-scorecards-valid.json ui-published/scorecards.json

echo "Published: ui-published/scorecards.json"
ls -lh ui-published/scorecards.json
