#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
REVIEW_DIR="reports/ui-wiring"
mkdir -p "$REVIEW_DIR"

REVIEW_LOG="$REVIEW_DIR/final-unified-ui-$TS.log"
REVIEW_SUMMARY="$REVIEW_DIR/final-unified-ui-$TS-summary.txt"
REVIEW_LATEST="$REVIEW_DIR/final-unified-ui-latest.log"
REVIEW_LATEST_SUMMARY="$REVIEW_DIR/final-unified-ui-latest-summary.txt"

finish_review_log() {
  RC=$?

  {
    echo
    echo "============================================================"
    echo "FINAL UNIFIED UI DEPLOYMENT SUMMARY"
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

COMPOSE_FINAL="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.final-ui.yml"

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "============================================================"
echo "CyberSOC Final Unified Production UI Deployment"
echo "============================================================"
echo "Started: $(date)"
echo

echo "=== 1. Ensure prerequisite views exist ==="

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
echo "=== 2. Create final UI directories ==="

mkdir -p \
  frontend-final-ui/cybersoc-data \
  frontend-final-ui/cybersoc-classic \
  frontend-final-ui/cybersoc-management

echo
echo "=== 3. Preserve current classic UI as fallback ==="

if docker ps --format '{{.Names}}' | grep -qx "$FRONTEND_CONTAINER"; then
  docker cp "$FRONTEND_CONTAINER":/usr/share/nginx/html/index.html frontend-final-ui/cybersoc-classic/index.html 2>/dev/null || true
fi

if [ ! -f frontend-final-ui/cybersoc-classic/index.html ]; then
  cat > frontend-final-ui/cybersoc-classic/index.html <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Classic Console</title>
</head>
<body style="background:#050817;color:#eef5ff;font-family:Arial;padding:40px">
  <h1>CyberSOC Classic Console</h1>
  <p>The classic console fallback was not captured. Use the final CyberSOC UI at <a href="/" style="color:#2fe7ff">/</a>.</p>
</body>
</html>
HTML
fi

echo
echo "=== 4. Redirect /cybersoc-management/ to final root UI ==="

cat > frontend-final-ui/cybersoc-management/index.html <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="0; url=/">
  <title>CyberSOC</title>
</head>
<body>
  <p>CyberSOC Management Center has been unified into the main UI. Redirecting to <a href="/">/</a>.</p>
</body>
</html>
HTML

echo
echo "=== 5. Create final UI data publisher ==="

cat > publish-final-ui-data.sh <<'PUBLISH'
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
PUBLISH

chmod +x publish-final-ui-data.sh

echo
echo "=== 6. Create final production root UI ==="

cat > frontend-final-ui/index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>CyberSOC Unified Operations Center</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    :root {
      --bg:#050817;
      --panel:#0f162c;
      --panel2:#111d35;
      --border:rgba(123,164,255,.18);
      --text:#eef5ff;
      --muted:#95a4c8;
      --cyan:#2fe7ff;
      --green:#42d392;
      --amber:#ffd166;
      --red:#ff6682;
    }
    * { box-sizing:border-box; }
    body {
      margin:0;
      font-family:Inter,Segoe UI,Arial,sans-serif;
      color:var(--text);
      background:radial-gradient(circle at top right,rgba(0,194,255,.12),transparent 34%),var(--bg);
    }
    .layout { display:grid; grid-template-columns:290px 1fr; min-height:100vh; }
    .side {
      position:sticky;
      top:0;
      height:100vh;
      overflow:auto;
      border-right:1px solid var(--border);
      background:rgba(5,8,23,.96);
      padding:18px;
    }
    .brand { display:flex; gap:12px; align-items:center; margin-bottom:18px; }
    .logo { width:38px; height:38px; border-radius:12px; background:linear-gradient(135deg,#13bfe8,#2fe7ff); display:grid; place-items:center; color:#00111a; font-weight:900; }
    .brand h1 { margin:0; font-size:18px; }
    .brand p { margin:2px 0 0; color:var(--muted); font-size:12px; }
    .nav-title { color:var(--muted); letter-spacing:.2em; text-transform:uppercase; font-size:11px; margin:20px 0 8px; }
    .nav a {
      display:block;
      color:#dbe7ff;
      text-decoration:none;
      padding:10px 12px;
      border:1px solid rgba(255,255,255,.06);
      background:rgba(255,255,255,.035);
      border-radius:12px;
      margin-bottom:8px;
      font-size:13px;
    }
    .nav a:hover { border-color:rgba(47,231,255,.35); color:var(--cyan); }
    .main { padding:28px; max-width:1600px; width:100%; }
    .hero {
      border:1px solid var(--border);
      background:linear-gradient(135deg,rgba(14,19,37,.97),rgba(4,22,45,.97));
      border-radius:24px;
      padding:28px;
      box-shadow:0 28px 90px rgba(0,0,0,.35);
    }
    .eyebrow { color:var(--cyan); letter-spacing:.32em; font-size:11px; text-transform:uppercase; }
    h2 { margin:0 0 8px; font-size:19px; }
    .hero h2 { margin:10px 0 8px; font-size:36px; }
    .muted { color:var(--muted); }
    .actions,.section-actions { display:flex; gap:10px; flex-wrap:wrap; margin-top:16px; }
    .btn {
      border:1px solid var(--border);
      background:#11182d;
      color:var(--text);
      padding:10px 13px;
      border-radius:12px;
      text-decoration:none;
      font-size:13px;
      cursor:pointer;
    }
    .btn.primary { background:linear-gradient(135deg,#13bfe8,#2fe7ff); color:#00101a; font-weight:800; }
    .filters { display:flex; gap:10px; margin-top:18px; flex-wrap:wrap; }
    .filters input,.filters select {
      background:rgba(255,255,255,.05);
      color:var(--text);
      border:1px solid var(--border);
      border-radius:12px;
      padding:10px 12px;
      min-width:230px;
    }
    .grid { display:grid; grid-template-columns:repeat(12,minmax(0,1fr)); gap:16px; margin-top:18px; }
    .card {
      grid-column:span 4;
      border:1px solid var(--border);
      background:rgba(14,19,37,.92);
      border-radius:18px;
      padding:18px;
      min-height:160px;
      box-shadow:0 18px 50px rgba(0,0,0,.24);
    }
    .wide { grid-column:span 12; }
    .tag {
      display:inline-block;
      border:1px solid rgba(47,231,255,.25);
      color:var(--cyan);
      padding:4px 8px;
      border-radius:999px;
      font-size:11px;
      margin-bottom:10px;
    }
    .metrics { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:8px; margin-top:12px; }
    .metric { background:rgba(255,255,255,.035); border:1px solid rgba(255,255,255,.07); border-radius:12px; padding:10px; }
    .metric .name { color:var(--muted); font-size:11px; text-transform:uppercase; letter-spacing:.08em; }
    .metric .value { margin-top:5px; font-size:20px; font-weight:800; overflow-wrap:anywhere; }
    .ok { color:var(--green); }
    .warn { color:var(--amber); }
    .bad { color:var(--red); }
    table { width:100%; border-collapse:collapse; font-size:12px; margin-top:12px; }
    th,td { border-bottom:1px solid rgba(255,255,255,.08); padding:8px; text-align:left; vertical-align:top; }
    th { color:var(--cyan); background:rgba(47,231,255,.04); }
    td { color:#dbe7ff; max-width:300px; overflow-wrap:anywhere; }
    .small { font-size:12px; }
    .footer { margin:30px 0; color:var(--muted); font-size:12px; }
    @media (max-width:1100px) {
      .layout { grid-template-columns:1fr; }
      .side { position:relative; height:auto; }
      .card { grid-column:span 12; }
      .metrics { grid-template-columns:1fr 1fr; }
    }
    @media (max-width:700px) { .metrics { grid-template-columns:1fr; } }
  </style>
</head>
<body>
<div class="layout">
  <aside class="side">
    <div class="brand">
      <div class="logo">SOC</div>
      <div>
        <h1>CyberSOC</h1>
        <p>Unified Operations Center</p>
      </div>
    </div>

    <div class="nav-title">Primary</div>
    <nav class="nav">
      <a href="#top">Executive Pulse</a>
      <a href="#command_center">Command Center</a>
      <a href="#live_alerts">Live Alerts</a>
      <a href="#integrations">Integrations</a>
      <a href="#parser_quality">Parser Quality</a>
      <a href="#endpoint_identity">Endpoint / Identity</a>
      <a href="#vulnerability">Vulnerability</a>
      <a href="#threat_intelligence">Threat Intel</a>
      <a href="#soar">SOAR</a>
    </nav>

    <div class="nav-title">Production</div>
    <nav class="nav">
      <a href="#production_go_live">Go-Live</a>
      <a href="#steady_state">Steady-State</a>
      <a href="#governance">Governance</a>
      <a href="#rollout">Rollout</a>
      <a href="#detection_qa">Detection QA</a>
      <a href="#data_quality">Data Quality</a>
      <a href="#compliance">Compliance</a>
      <a href="#executive_pack">Executive Pack</a>
      <a href="#dr_resilience">DR Resilience</a>
      <a href="#performance_capacity">Performance</a>
    </nav>

    <div class="nav-title">External</div>
    <nav class="nav">
      <a id="grafanaSide" target="_blank">Grafana Dashboards</a>
      <a href="/cybersoc-classic/">Classic Console Fallback</a>
      <a href="/cybersoc-data/final-ui.json" target="_blank">Live UI Data JSON</a>
    </nav>
  </aside>

  <main class="main" id="top">
    <section class="hero">
      <div class="eyebrow">Final Production UI</div>
      <h2>CyberSOC Unified Operations Center</h2>
      <p class="muted">
        One live UI for Day 1–29 operations: telemetry, alerts, incidents, enrichment,
        endpoint visibility, identity, vulnerabilities, threat intelligence, SOAR,
        governance, compliance, executive reporting, backup/DR, performance, retention,
        and capacity.
      </p>
      <div class="actions">
        <a class="btn primary" id="grafanaHome" target="_blank">Open Grafana</a>
        <a class="btn" href="/cybersoc-classic/">Classic Console Fallback</a>
        <button class="btn" onclick="location.reload()">Refresh</button>
      </div>
      <div class="filters">
        <input id="searchBox" placeholder="Search modules, views, owners, status...">
        <select id="categoryFilter"><option value="">All categories</option></select>
      </div>
      <p class="muted small" id="generatedAt">Loading live data...</p>
    </section>

    <div class="grid" id="summaryGrid"></div>
    <div class="grid" id="sectionsGrid"></div>

    <p class="footer">
      This UI is powered by PostgreSQL operational views and evidence tables. Grafana is used for drill-down charts.
      Operational scripts remain server-side and approval-controlled.
    </p>
  </main>
</div>

<script>
const DATA_URL = "/cybersoc-data/final-ui.json?v=" + Date.now();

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
  if (typeof v === "object") return JSON.stringify(v).slice(0,180);
  return String(v).slice(0,180);
}

function metricEntries(score) {
  if (!score || typeof score !== "object") return [];
  return Object.entries(score)
    .filter(([k,v]) => !String(k).startsWith("_") && typeof v !== "object")
    .slice(0,12);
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

  const keys = Object.keys(first).slice(0,9);
  const head = keys.map(k => "<th>" + esc(k) + "</th>").join("");
  const body = rows.slice(0,10).map(row => {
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

  const actions = Array.isArray(section.actions)
    ? section.actions.map(a => `<span class="tag">${esc(a)}</span>`).join(" ")
    : "";

  return `
    <article class="card wide searchable-section" id="${esc(section.id)}" data-category="${esc(section.category || "")}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
      <span class="tag">${esc(section.category || "CyberSOC")}</span>
      <h2>${esc(section.title)}</h2>
      <p class="muted">${esc(section.description || "")}</p>
      <p class="muted small">Score view: ${esc(section.score_view || "-")} | Detail view: ${esc(section.detail_view || "-")}</p>
      ${metricHtml}
      <div class="section-actions">
        <a class="btn" target="_blank" href="${grafanaUrl(section.grafana_uid)}">Open Grafana Drill-Down</a>
        <a class="btn" href="/cybersoc-data/final-ui.json" target="_blank">Open Live JSON</a>
      </div>
      <div class="section-actions">${actions}</div>
      ${renderTable(section.rows)}
    </article>`;
}

function renderSummary(sections) {
  return sections.map(section => {
    const cls = statusClass(section);
    const metrics = metricEntries(section.score);
    const m = metrics[0] || ["status","open"];
    return `
      <article class="card searchable-card" data-category="${esc(section.category || "")}" data-search="${esc(JSON.stringify(section).toLowerCase())}">
        <span class="tag">${esc(section.category || "CyberSOC")}</span>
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
  const cat = document.getElementById("categoryFilter").value || "";
  document.querySelectorAll(".searchable-card,.searchable-section").forEach(el => {
    const okQ = !q || (el.dataset.search || "").includes(q);
    const okC = !cat || (el.dataset.category || "") === cat;
    el.style.display = okQ && okC ? "" : "none";
  });
}

async function init() {
  const res = await fetch(DATA_URL, {cache:"no-store"});
  const data = await res.json();
  const sections = (data.sections || []).sort((a,b) => (a.order || 0) - (b.order || 0));

  document.getElementById("generatedAt").textContent = "Generated: " + (data.generated_at || "unknown");
  document.getElementById("grafanaHome").href = grafanaUrl();
  document.getElementById("grafanaSide").href = grafanaUrl();

  const cats = [...new Set(sections.map(s => s.category || "CyberSOC"))].sort();
  const filter = document.getElementById("categoryFilter");
  cats.forEach(c => {
    const opt = document.createElement("option");
    opt.value = c;
    opt.textContent = c;
    filter.appendChild(opt);
  });

  document.getElementById("summaryGrid").innerHTML = renderSummary(sections);
  document.getElementById("sectionsGrid").innerHTML = sections.map(renderSection).join("");

  document.getElementById("searchBox").addEventListener("input", applyFilter);
  document.getElementById("categoryFilter").addEventListener("change", applyFilter);
}

init().catch(err => {
  document.getElementById("generatedAt").innerHTML =
    '<span class="bad">Failed to load CyberSOC data: ' + esc(err.message) + '</span>';
});
</script>
</body>
</html>
HTML

echo
echo "=== 7. Create final Docker Compose override ==="

cat > docker-compose.final-ui.yml <<'YAML'
services:
  frontend:
    volumes:
      - ./frontend-final-ui/index.html:/usr/share/nginx/html/index.html:ro
      - ./frontend-final-ui/cybersoc-data:/usr/share/nginx/html/cybersoc-data:ro
      - ./frontend-final-ui/cybersoc-classic:/usr/share/nginx/html/cybersoc-classic:ro
      - ./frontend-final-ui/cybersoc-management:/usr/share/nginx/html/cybersoc-management:ro
YAML

echo
echo "=== 8. Create production startup helper ==="

cat > up-cybersoc-final-ui.sh <<'EOF2'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./publish-final-ui-data.sh

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.final-ui.yml \
  up -d --force-recreate frontend
EOF2

chmod +x up-cybersoc-final-ui.sh

echo
echo "=== 9. Publish UI data and recreate frontend ==="

./publish-final-ui-data.sh

$COMPOSE_FINAL up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 10. Install UI data refresh cron ==="

(
  crontab -l 2>/dev/null | grep -v 'publish-final-ui-data.sh'
  echo "*/5 * * * * cd /home/sajjad/cybersoc-platform && ./publish-final-ui-data.sh >> /tmp/cybersoc-final-ui-data.log 2>&1"
) | crontab -

echo
echo "=== 11. Create verification script ==="

cat > verify-final-unified-cybersoc-ui.sh <<'VERIFY'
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
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.final-ui.yml"

echo "============================================================"
echo "CyberSOC Final Unified UI Verification"
echo "============================================================"

FAIL=0

echo
echo "=== 1. Route checks ==="
for url in \
  https://127.0.0.1/ \
  https://127.0.0.1/cybersoc-data/final-ui.json \
  https://127.0.0.1/cybersoc-classic/ \
  https://127.0.0.1/cybersoc-management/
do
  CODE=$(curl -k -s -o /tmp/final-ui-route.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/final-ui-route.out 2>/dev/null || echo 0)
  echo "$url | HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    FAIL=$((FAIL + 1))
  fi
done

echo
echo "=== 2. Validate final UI JSON sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("frontend-final-ui/cybersoc-data/final-ui.json")
data = json.loads(p.read_text())
sections = {s.get("id"): s for s in data.get("sections", [])}

required = [
  "command_center",
  "live_alerts",
  "integrations",
  "parser_quality",
  "endpoint_identity",
  "vulnerability",
  "threat_intelligence",
  "soar",
  "executive_maturity",
  "production_go_live",
  "steady_state",
  "governance",
  "rollout",
  "detection_qa",
  "data_quality",
  "compliance",
  "executive_pack",
  "dr_resilience",
  "performance_capacity"
]

missing = [x for x in required if x not in sections]
print("generated_at:", data.get("generated_at"))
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

    print(f"{sid:24s} | {state:30s} | {s.get('title')}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 3. Confirm support views exist ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_executive_soc_kpis',
    'vw_log_source_ingestion_health',
    'vw_day21_steady_state_score',
    'vw_parser_quality_summary',
    'vw_endpoint_visibility',
    'vw_identity_event_summary',
    'vw_vulnerability_kpis',
    'vw_ti_kpis',
    'vw_soar_kpis',
    'vw_day20_go_live_score',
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
echo "=== 4. Key scorecard data ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select 'Steady state' as area, row_to_json(x) from (select * from vw_day21_steady_state_score) x;
select 'Data quality' as area, row_to_json(x) from (select * from vw_day25_data_quality_score) x;
select 'Compliance' as area, row_to_json(x) from (select * from vw_day26_compliance_score) x;
select 'Executive pack' as area, row_to_json(x) from (select * from vw_day27_executive_pack_score) x;
select 'DR resilience' as area, row_to_json(x) from (select * from vw_day28_dr_resilience_score) x;
select 'Performance' as area, row_to_json(x) from (select * from vw_day29_performance_score) x;
SQL

echo
echo "=== 5. Cron confirmation ==="
crontab -l | grep publish-final-ui-data || true

echo
echo "=== 6. Final result ==="
if [ "$FAIL" -eq 0 ]; then
  echo "PASS: One final unified CyberSOC UI is live at https://10.50.35.186/"
else
  echo "ATTENTION: $FAIL route check(s) failed."
  exit 1
fi

echo
echo "Production UI:"
echo "https://10.50.35.186/"
echo
echo "Classic fallback only:"
echo "https://10.50.35.186/cybersoc-classic/"
VERIFY

chmod +x verify-final-unified-cybersoc-ui.sh

echo
echo "=== 12. Verify final unified UI ==="

./verify-final-unified-cybersoc-ui.sh

echo
echo "============================================================"
echo "FINAL UNIFIED CYBERSOC UI IS DEPLOYED"
echo "============================================================"
echo "Primary production UI:"
echo "https://10.50.35.186/"
echo
echo "Fallback only:"
echo "https://10.50.35.186/cybersoc-classic/"
echo
echo "Startup helper:"
echo "./up-cybersoc-final-ui.sh"
echo
echo "Latest review log:"
echo "$REVIEW_LATEST"
echo "============================================================"
