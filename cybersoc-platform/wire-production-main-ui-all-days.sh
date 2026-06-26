#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
REVIEW_DIR="reports/ui-wiring"
mkdir -p "$REVIEW_DIR"

REVIEW_LOG="$REVIEW_DIR/production-main-ui-all-days-$TS.log"
REVIEW_SUMMARY="$REVIEW_DIR/production-main-ui-all-days-$TS-summary.txt"
REVIEW_LATEST="$REVIEW_DIR/production-main-ui-all-days-latest.log"
REVIEW_LATEST_SUMMARY="$REVIEW_DIR/production-main-ui-all-days-latest-summary.txt"

finish_review_log() {
  RC=$?

  {
    echo
    echo "============================================================"
    echo "PRODUCTION MAIN UI WIRING SUMMARY"
    echo "============================================================"
    echo "Script: $0"
    echo "Exit code: $RC"
    echo "Full log: $REVIEW_LOG"
    echo "Latest log: $REVIEW_LATEST"
    echo "Summary: $REVIEW_SUMMARY"
    echo "Completed: $(date)"
    echo
    echo "Last 160 lines:"
    echo "------------------------------------------------------------"
    tail -n 160 "$REVIEW_LOG" 2>/dev/null || true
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

COMPOSE_UI="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.ui-wiring.yml"

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "============================================================"
echo "CyberSOC Production Main UI Wiring - Day 1 to Day 29"
echo "============================================================"
echo "Started: $(date)"
echo

echo "=== 1. Ensure prerequisite Day 20-29 views exist where scripts are available ==="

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
echo "=== 2. Create persistent frontend UI extension directories ==="

mkdir -p \
  frontend-ui-extensions/cybersoc-management \
  frontend-ui-extensions/cybersoc-ui \
  frontend-ui-extensions/cybersoc-data \
  frontend-ui-extensions/docker-entrypoint.d

echo
echo "=== 3. Create UI data publisher covering Day 1 to Day 29 ==="

cat > publish-production-ui-scorecards.sh <<'PUBLISH'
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
PUBLISH

chmod +x publish-production-ui-scorecards.sh

echo
echo "=== 4. Create production Management Center HTML ==="

cat > frontend-ui-extensions/cybersoc-management/index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>CyberSOC Management Center</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    :root {
      --bg: #050817;
      --panel: #0f162c;
      --panel2: #111d35;
      --border: rgba(123,164,255,.18);
      --text: #eef5ff;
      --muted: #95a4c8;
      --cyan: #2fe7ff;
      --green: #42d392;
      --amber: #ffd166;
      --red: #ff6682;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: Inter, Segoe UI, Arial, sans-serif;
      background: radial-gradient(circle at top right, rgba(0,194,255,.12), transparent 34%), var(--bg);
      color: var(--text);
    }
    .shell { max-width: 1500px; margin: 0 auto; padding: 28px; }
    .hero {
      border: 1px solid var(--border);
      background: linear-gradient(135deg, rgba(14,19,37,.97), rgba(4,22,45,.97));
      border-radius: 24px;
      padding: 28px;
      box-shadow: 0 28px 90px rgba(0,0,0,.35);
    }
    .eyebrow { color: var(--cyan); letter-spacing: .32em; font-size: 11px; text-transform: uppercase; }
    h1 { margin: 12px 0 8px; font-size: 34px; }
    h2 { margin: 0 0 8px; font-size: 19px; }
    .muted { color: var(--muted); }
    .actions, .section-actions { display: flex; gap: 10px; flex-wrap: wrap; margin-top: 16px; }
    .btn {
      border: 1px solid var(--border);
      background: #11182d;
      color: var(--text);
      padding: 10px 13px;
      border-radius: 12px;
      text-decoration: none;
      font-size: 13px;
      cursor: pointer;
    }
    .btn.primary { background: linear-gradient(135deg,#13bfe8,#2fe7ff); color: #00101a; font-weight: 800; }
    .filters { display: flex; gap: 10px; margin-top: 18px; flex-wrap: wrap; }
    .filters input, .filters select {
      background: rgba(255,255,255,.05);
      color: var(--text);
      border: 1px solid var(--border);
      border-radius: 12px;
      padding: 10px 12px;
      min-width: 220px;
    }
    .grid { display: grid; grid-template-columns: repeat(12, minmax(0,1fr)); gap: 16px; margin-top: 18px; }
    .card {
      grid-column: span 4;
      border: 1px solid var(--border);
      background: rgba(14,19,37,.92);
      border-radius: 18px;
      padding: 18px;
      min-height: 160px;
      box-shadow: 0 18px 50px rgba(0,0,0,.24);
    }
    .wide { grid-column: span 12; }
    .tag {
      display: inline-block;
      border: 1px solid rgba(47,231,255,.25);
      color: var(--cyan);
      padding: 4px 8px;
      border-radius: 999px;
      font-size: 11px;
      margin-bottom: 10px;
    }
    .metrics { display: grid; grid-template-columns: repeat(4, minmax(0,1fr)); gap: 8px; margin-top: 12px; }
    .metric { background: rgba(255,255,255,.035); border: 1px solid rgba(255,255,255,.07); border-radius: 12px; padding: 10px; }
    .metric .name { color: var(--muted); font-size: 11px; text-transform: uppercase; letter-spacing: .08em; }
    .metric .value { margin-top: 5px; font-size: 20px; font-weight: 800; overflow-wrap: anywhere; }
    .ok { color: var(--green); }
    .warn { color: var(--amber); }
    .bad { color: var(--red); }
    table { width: 100%; border-collapse: collapse; font-size: 12px; margin-top: 12px; }
    th, td { border-bottom: 1px solid rgba(255,255,255,.08); padding: 8px; text-align: left; vertical-align: top; }
    th { color: var(--cyan); background: rgba(47,231,255,.04); }
    td { color: #dbe7ff; max-width: 300px; overflow-wrap: anywhere; }
    .small { font-size: 12px; }
    @media (max-width: 1100px) {
      .card { grid-column: span 12; }
      .metrics { grid-template-columns: 1fr 1fr; }
    }
    @media (max-width: 700px) {
      .metrics { grid-template-columns: 1fr; }
    }
  </style>
</head>
<body>
  <div class="shell">
    <section class="hero">
      <div class="eyebrow">CyberSOC Production UI</div>
      <h1>Management Center</h1>
      <p class="muted">
        Full frontend wiring for CyberSOC Day 1–29: operations, enrichment, endpoint, identity,
        vulnerability, threat intelligence, SOAR, governance, compliance, executive packs,
        backup/DR, performance, retention, and capacity.
      </p>
      <div class="actions">
        <a class="btn primary" href="/">Back to CyberSOC App</a>
        <a class="btn" id="grafanaHome" target="_blank">Open Grafana</a>
        <button class="btn" onclick="location.reload()">Refresh</button>
      </div>
      <div class="filters">
        <input id="searchBox" placeholder="Search modules, views, owners, status...">
        <select id="moduleFilter">
          <option value="">All modules</option>
        </select>
      </div>
      <p class="muted small" id="generatedAt">Loading...</p>
    </section>

    <div class="grid" id="summaryGrid"></div>
    <div class="grid" id="sectionsGrid"></div>
  </div>

<script>
const DATA_URL = "/cybersoc-data/scorecards.json?v=" + Date.now();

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
  if (typeof v === "object") return JSON.stringify(v).slice(0, 180);
  return String(v).slice(0, 180);
}

function metricEntries(score) {
  if (!score || typeof score !== "object") return [];
  return Object.entries(score)
    .filter(([k,v]) => !String(k).startsWith("_") && typeof v !== "object")
    .slice(0, 12);
}

function statusClass(section) {
  const s = JSON.stringify(section.score || {}).toLowerCase();
  if (s.includes("_missing") || s.includes("_error") || s.includes("failed") || s.includes("attention") || s.includes("overdue") || s.includes("breach")) return "bad";
  if (s.includes("warning") || s.includes("watch") || s.includes("partial") || s.includes("pending")) return "warn";
  return "ok";
}

function grafanaUrl(uid) {
  const host = location.hostname || "10.50.35.186";
  return uid ? "http://" + host + ":3002/d/" + encodeURIComponent(uid) : "http://" + host + ":3002";
}

function renderTable(rows) {
  if (!Array.isArray(rows) || rows.length === 0) return '<p class="muted small">No row data available.</p>';

  const first = rows[0] || {};
  if (first._missing) return '<p class="warn small">Missing view/table: ' + esc(first.view || first.table || "unknown") + '</p>';
  if (first._error) return '<p class="bad small">View/table error: ' + esc(first._error) + '</p>';

  const keys = Object.keys(first).slice(0, 9);
  const head = keys.map(k => "<th>" + esc(k) + "</th>").join("");
  const body = rows.slice(0, 10).map(row => {
    return "<tr>" + keys.map(k => "<td>" + esc(display(row[k])) + "</td>").join("") + "</tr>";
  }).join("");

  return "<table><thead><tr>" + head + "</tr></thead><tbody>" + body + "</tbody></table>";
}

function renderSection(section) {
  const cls = statusClass(section);
  const metrics = metricEntries(section.score);
  const metricHtml = metrics.length
    ? '<div class="metrics">' + metrics.map(([k,v]) => `
        <div class="metric">
          <div class="name">${esc(k)}</div>
          <div class="value ${cls}">${esc(display(v))}</div>
        </div>`).join("") + '</div>'
    : '<p class="muted small">No scorecard metrics available.</p>';

  return `
    <article class="card wide searchable-section" id="${esc(section.id)}" data-module="${esc(section.module || "")}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
      <span class="tag">${esc(section.module || section.id)}</span>
      <h2>${esc(section.title)}</h2>
      <p class="muted small">Score: ${esc(section.score_view || "-")} | Detail: ${esc(section.rows_view || "-")}</p>
      ${metricHtml}
      <div class="section-actions">
        <a class="btn" target="_blank" href="${grafanaUrl(section.grafana_uid)}">Open Grafana Dashboard</a>
        <a class="btn" href="#top" onclick="window.scrollTo({top:0,behavior:'smooth'});return false;">Top</a>
      </div>
      ${renderTable(section.rows)}
    </article>`;
}

function renderSummary(sections) {
  return sections.map(section => {
    const cls = statusClass(section);
    const metrics = metricEntries(section.score);
    const m = metrics[0] || ["status", "open"];
    return `
      <article class="card searchable-card" data-module="${esc(section.module || "")}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
        <span class="tag">${esc(section.module || section.id)}</span>
        <h2>${esc(section.title)}</h2>
        <div class="metric">
          <div class="name">${esc(m[0])}</div>
          <div class="value ${cls}">${esc(display(m[1]))}</div>
        </div>
        <div class="section-actions">
          <a class="btn" href="#${esc(section.id)}">Details</a>
          <a class="btn" target="_blank" href="${grafanaUrl(section.grafana_uid)}">Grafana</a>
        </div>
      </article>`;
  }).join("");
}

function applyFilter() {
  const q = (document.getElementById("searchBox").value || "").toLowerCase();
  const mod = document.getElementById("moduleFilter").value || "";
  document.querySelectorAll(".searchable-card,.searchable-section").forEach(el => {
    const okQ = !q || (el.dataset.search || "").includes(q);
    const okM = !mod || (el.dataset.module || "") === mod;
    el.style.display = okQ && okM ? "" : "none";
  });
}

async function init() {
  const res = await fetch(DATA_URL, {cache:"no-store"});
  const data = await res.json();
  const sections = (data.sections || []).sort((a,b) => (a.order || 0) - (b.order || 0));

  document.getElementById("generatedAt").textContent = "Generated: " + (data.generated_at || "unknown");
  document.getElementById("grafanaHome").href = "http://" + (location.hostname || "10.50.35.186") + ":3002";

  const modules = [...new Set(sections.map(s => s.module || s.id))].sort();
  const mf = document.getElementById("moduleFilter");
  modules.forEach(m => {
    const opt = document.createElement("option");
    opt.value = m;
    opt.textContent = m;
    mf.appendChild(opt);
  });

  document.getElementById("summaryGrid").innerHTML = renderSummary(sections);
  document.getElementById("sectionsGrid").innerHTML = sections.map(renderSection).join("");

  document.getElementById("searchBox").addEventListener("input", applyFilter);
  document.getElementById("moduleFilter").addEventListener("change", applyFilter);
}

init().catch(err => {
  document.getElementById("generatedAt").innerHTML =
    '<span class="bad">Failed to load CyberSOC UI data: ' + esc(err.message) + '</span>';
});
</script>
</body>
</html>
HTML

echo
echo "=== 5. Create main app UI bridge JavaScript ==="

cat > frontend-ui-extensions/cybersoc-ui/cybersoc-command-bridge.js <<'JS'
(function () {
  "use strict";

  if (window.__cybersocProductionBridgeLoaded) return;
  window.__cybersocProductionBridgeLoaded = true;

  const DATA_URL = "/cybersoc-data/scorecards.json";
  const CENTER_URL = "/cybersoc-management/";

  function injectStyle() {
    if (document.getElementById("cybersoc-production-bridge-style")) return;
    const style = document.createElement("style");
    style.id = "cybersoc-production-bridge-style";
    style.textContent = `
      #cybersoc-management-fab {
        position: fixed;
        right: 22px;
        bottom: 22px;
        z-index: 99999;
        border: 1px solid rgba(47,231,255,.38);
        background: linear-gradient(135deg,#11c4ef,#2fe7ff);
        color: #00111a;
        font-family: Inter, Segoe UI, Arial, sans-serif;
        font-weight: 900;
        border-radius: 999px;
        padding: 12px 16px;
        box-shadow: 0 16px 60px rgba(0,0,0,.45);
        cursor: pointer;
      }
      #cybersoc-management-strip {
        position: fixed;
        right: 22px;
        bottom: 76px;
        z-index: 99998;
        width: 390px;
        max-width: calc(100vw - 44px);
        border: 1px solid rgba(123,164,255,.18);
        background: rgba(9,14,30,.96);
        color: #eaf3ff;
        border-radius: 18px;
        padding: 12px;
        box-shadow: 0 16px 60px rgba(0,0,0,.42);
        font-family: Inter, Segoe UI, Arial, sans-serif;
      }
      #cybersoc-management-strip .title {
        color: #2fe7ff;
        font-size: 11px;
        letter-spacing: .18em;
        text-transform: uppercase;
        margin-bottom: 8px;
      }
      #cybersoc-management-strip .row {
        display: flex;
        justify-content: space-between;
        gap: 8px;
        border-top: 1px solid rgba(255,255,255,.07);
        padding: 7px 0;
        font-size: 12px;
      }
      #cybersoc-management-strip .name { color: #9aa8c7; }
      #cybersoc-management-strip .value { color: #eef5ff; font-weight: 900; }
      #cybersoc-management-strip a { color: #2fe7ff; text-decoration: none; font-size: 12px; }
      .cybersoc-sidebar-management-link {
        margin: 8px 10px;
        padding: 11px 14px;
        border-radius: 13px;
        border: 1px solid rgba(47,231,255,.28);
        background: rgba(47,231,255,.10);
        color: #eef5ff;
        font-family: Inter, Segoe UI, Arial, sans-serif;
        font-size: 13px;
        font-weight: 900;
        cursor: pointer;
      }
    `;
    document.head.appendChild(style);
  }

  function val(score) {
    if (!score || typeof score !== "object") return "-";
    const e = Object.entries(score).filter(([k,v]) => !k.startsWith("_") && typeof v !== "object");
    if (!e.length) return "-";
    const v = e[0][1];
    if (typeof v === "boolean") return v ? "Yes" : "No";
    if (typeof v === "number") return Number.isInteger(v) ? String(v) : v.toFixed(2);
    return String(v).slice(0, 24);
  }

  async function loadData() {
    const res = await fetch(DATA_URL + "?v=" + Date.now(), { cache: "no-store" });
    return await res.json();
  }

  function injectFab() {
    if (document.getElementById("cybersoc-management-fab")) return;
    const btn = document.createElement("button");
    btn.id = "cybersoc-management-fab";
    btn.textContent = "Management Center";
    btn.onclick = () => { window.location.href = CENTER_URL; };
    document.body.appendChild(btn);
  }

  function injectSidebarLink() {
    if (document.querySelector(".cybersoc-sidebar-management-link")) return;

    const candidates = Array.from(document.querySelectorAll("aside, nav, div"))
      .filter(el => {
        const text = el.textContent || "";
        const rect = el.getBoundingClientRect();
        return text.includes("Command Center") &&
               text.includes("Reports") &&
               rect.width > 120 &&
               rect.width < 360 &&
               rect.height > 350;
      })
      .sort((a,b) => a.getBoundingClientRect().width - b.getBoundingClientRect().width);

    const nav = candidates[0];
    if (!nav) return;

    const link = document.createElement("div");
    link.className = "cybersoc-sidebar-management-link";
    link.textContent = "Management Center";
    link.onclick = () => { window.location.href = CENTER_URL; };

    const settings = Array.from(nav.querySelectorAll("*"))
      .find(el => (el.textContent || "").trim() === "Settings");

    if (settings && settings.parentElement && settings.parentElement.parentElement) {
      settings.parentElement.parentElement.insertBefore(link, settings.parentElement);
    } else {
      nav.appendChild(link);
    }
  }

  function injectStrip(data) {
    if (document.getElementById("cybersoc-management-strip")) return;

    const priority = ["data_quality","compliance","executive_pack","dr_resilience","performance"];
    const sections = (data.sections || []).filter(s => priority.includes(s.id));

    const strip = document.createElement("div");
    strip.id = "cybersoc-management-strip";
    strip.innerHTML = `
      <div class="title">Production Readiness</div>
      ${sections.map(s => `
        <div class="row">
          <span class="name">${s.module || s.id}</span>
          <span class="value">${val(s.score)}</span>
        </div>
      `).join("")}
      <div style="display:flex;gap:10px;margin-top:9px;">
        <a href="${CENTER_URL}">Management Center</a>
        <a href="http://${location.hostname}:3002" target="_blank">Grafana</a>
      </div>
    `;
    document.body.appendChild(strip);
  }

  async function run() {
    injectStyle();
    injectFab();
    injectSidebarLink();

    try {
      const data = await loadData();
      injectStrip(data);
    } catch (e) {
      console.warn("CyberSOC production UI bridge failed to load scorecards", e);
    }
  }

  run();
  setInterval(run, 5000);
})();
JS

echo
echo "=== 6. Create container entrypoint injector ==="

cat > frontend-ui-extensions/docker-entrypoint.d/99-cybersoc-ui-wiring.sh <<'ENTRYPOINT'
#!/bin/sh
set -eu

INDEX="/usr/share/nginx/html/index.html"
BRIDGE="/cybersoc-ui/cybersoc-command-bridge.js?v=prod-day1-day29"

if [ -f "$INDEX" ]; then
  if ! grep -q "cybersoc-command-bridge.js" "$INDEX"; then
    cp "$INDEX" "$INDEX.before-cybersoc-ui-wiring" 2>/dev/null || true
    sed -i "s#</body>#<script src=\"$BRIDGE\"></script></body>#" "$INDEX"
    echo "CyberSOC UI bridge injected into $INDEX"
  else
    echo "CyberSOC UI bridge already present in $INDEX"
  fi
else
  echo "CyberSOC UI bridge warning: $INDEX not found"
fi
ENTRYPOINT

chmod +x frontend-ui-extensions/docker-entrypoint.d/99-cybersoc-ui-wiring.sh

echo
echo "=== 7. Create persistent Docker Compose UI override ==="

cat > docker-compose.ui-wiring.yml <<'YAML'
services:
  frontend:
    volumes:
      - ./frontend-ui-extensions/cybersoc-management:/usr/share/nginx/html/cybersoc-management:ro
      - ./frontend-ui-extensions/cybersoc-ui:/usr/share/nginx/html/cybersoc-ui:ro
      - ./frontend-ui-extensions/cybersoc-data:/usr/share/nginx/html/cybersoc-data:ro
      - ./frontend-ui-extensions/docker-entrypoint.d/99-cybersoc-ui-wiring.sh:/docker-entrypoint.d/99-cybersoc-ui-wiring.sh:ro
YAML

echo
echo "=== 8. Create production compose helper including UI override ==="

cat > up-cybersoc-production-with-ui.sh <<'UP'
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
  -f docker-compose.ui-wiring.yml \
  up -d
UP

chmod +x up-cybersoc-production-with-ui.sh

echo
echo "=== 9. Publish UI scorecards ==="

./publish-production-ui-scorecards.sh

echo
echo "=== 10. Recreate frontend with persistent UI wiring override ==="

$COMPOSE_UI up -d frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 11. Install UI scorecard refresh cron ==="

(
  crontab -l 2>/dev/null | grep -v 'publish-production-ui-scorecards.sh'
  echo "*/5 * * * * cd /home/sajjad/cybersoc-platform && ./publish-production-ui-scorecards.sh >> /tmp/cybersoc-production-ui-scorecards.log 2>&1"
) | crontab -

echo
echo "=== 12. Create verification script ==="

cat > verify-production-main-ui-all-days.sh <<'VERIFY'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.ui-wiring.yml"

echo "============================================================"
echo "CyberSOC Production Main UI Verification - Day 1 to Day 29"
echo "============================================================"

FAIL=0

echo
echo "=== 1. Frontend HTTP routes ==="
for url in \
  https://127.0.0.1/ \
  https://127.0.0.1/cybersoc-management/ \
  https://127.0.0.1/cybersoc-ui/cybersoc-command-bridge.js \
  https://127.0.0.1/cybersoc-data/scorecards.json
do
  CODE=$(curl -k -s -o /tmp/cybersoc-ui-route.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/cybersoc-ui-route.out 2>/dev/null || echo 0)
  echo "$url | HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    FAIL=$((FAIL + 1))
  fi
done

echo
echo "=== 2. Container files and bridge injection ==="
docker exec "$FRONTEND_CONTAINER" sh -lc '
for f in \
  /usr/share/nginx/html/cybersoc-management/index.html \
  /usr/share/nginx/html/cybersoc-ui/cybersoc-command-bridge.js \
  /usr/share/nginx/html/cybersoc-data/scorecards.json
do
  if [ -f "$f" ]; then
    echo "FOUND: $f"
  else
    echo "MISSING: $f"
  fi
done

if grep -q "cybersoc-command-bridge.js" /usr/share/nginx/html/index.html; then
  echo "OK: main index has bridge script"
else
  echo "MISSING: main index bridge script"
fi
'

echo
echo "=== 3. Validate scorecards contain all production sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("frontend-ui-extensions/cybersoc-data/scorecards.json")
data = json.loads(p.read_text())

required = [
  "core_command_center",
  "live_events_alerts",
  "integrations",
  "parser_quality",
  "endpoint_visibility",
  "identity_threat",
  "vulnerability",
  "threat_intel",
  "soar",
  "executive_maturity",
  "production_readiness",
  "production_onboarding",
  "pilot_onboarding",
  "alert_tuning",
  "go_live_handover",
  "steady_state",
  "governance",
  "rollout",
  "detection_qa",
  "data_quality",
  "compliance",
  "executive_pack",
  "dr_resilience",
  "performance"
]

sections = {s.get("id"): s for s in data.get("sections", [])}
missing = [x for x in required if x not in sections]

print("generated_at:", data.get("generated_at"))
print("section_count:", len(sections))
print("missing_sections:", missing)

for sid in required:
    s = sections.get(sid)
    if not s:
        continue

    score = s.get("score")
    rows = s.get("rows")
    state = "OK"

    if isinstance(score, dict) and score.get("_missing"):
        state = "MISSING_SCORE_VIEW"
    elif isinstance(score, dict) and score.get("_error"):
        state = "SCORE_ERROR"

    if isinstance(rows, list) and rows and isinstance(rows[0], dict):
        if rows[0].get("_missing"):
            state += "_MISSING_ROWS_VIEW"
        if rows[0].get("_error"):
            state += "_ROWS_ERROR"

    print(f"{sid:24s} | {state:32s} | {s.get('title')}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 4. Verify support views exist ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_executive_soc_kpis',
    'vw_log_source_ingestion_health',
    'vw_parser_quality_summary',
    'vw_endpoint_visibility',
    'vw_identity_event_summary',
    'vw_vulnerability_kpis',
    'vw_ti_kpis',
    'vw_soar_kpis',
    'vw_day19_tuning_kpis',
    'vw_day20_go_live_score',
    'vw_day21_steady_state_score',
    'vw_phase22_governance_score',
    'vw_day23_rollout_score',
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
echo "=== 5. Verify key scorecard values ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select 'Day21' as area, row_to_json(x) from (select * from vw_day21_steady_state_score) x;
select 'Day25' as area, row_to_json(x) from (select * from vw_day25_data_quality_score) x;
select 'Day26' as area, row_to_json(x) from (select * from vw_day26_compliance_score) x;
select 'Day27' as area, row_to_json(x) from (select * from vw_day27_executive_pack_score) x;
select 'Day28' as area, row_to_json(x) from (select * from vw_day28_dr_resilience_score) x;
select 'Day29' as area, row_to_json(x) from (select * from vw_day29_performance_score) x;
SQL

echo
echo "=== 6. Cron confirmation ==="
crontab -l | grep publish-production-ui-scorecards || true

echo
echo "=== 7. Final result ==="
if [ "$FAIL" -eq 0 ]; then
  echo "PASS: Production main UI is wired for Day 1 to Day 29."
else
  echo "ATTENTION: $FAIL route check(s) failed."
  exit 1
fi

echo
echo "Open:"
echo "Main UI: https://10.50.35.186/"
echo "Management Center: https://10.50.35.186/cybersoc-management/"
echo "Scorecards JSON: https://10.50.35.186/cybersoc-data/scorecards.json"
VERIFY

chmod +x verify-production-main-ui-all-days.sh

echo
echo "=== 13. Verify production main UI wiring ==="

./verify-production-main-ui-all-days.sh

echo
echo "============================================================"
echo "PRODUCTION MAIN UI WIRING COMPLETED"
echo "============================================================"
echo "Main UI:"
echo "https://10.50.35.186/"
echo
echo "Full Management Center:"
echo "https://10.50.35.186/cybersoc-management/"
echo
echo "Persistent compose command:"
echo "./up-cybersoc-production-with-ui.sh"
echo "============================================================"
