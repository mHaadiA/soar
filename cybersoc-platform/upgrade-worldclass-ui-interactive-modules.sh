#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
REVIEW_DIR="reports/ui-wiring"
mkdir -p "$REVIEW_DIR"

REVIEW_LOG="$REVIEW_DIR/interactive-ui-upgrade-$TS.log"
REVIEW_SUMMARY="$REVIEW_DIR/interactive-ui-upgrade-$TS-summary.txt"
REVIEW_LATEST="$REVIEW_DIR/interactive-ui-upgrade-latest.log"
REVIEW_LATEST_SUMMARY="$REVIEW_DIR/interactive-ui-upgrade-latest-summary.txt"

finish_review_log() {
  RC=$?

  {
    echo
    echo "============================================================"
    echo "INTERACTIVE UI UPGRADE SUMMARY"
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

COMPOSE_UI="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  -f docker-compose.worldclass-ui.yml"

echo "============================================================"
echo "CyberSOC Interactive UI Upgrade"
echo "============================================================"
echo "Started: $(date)"
echo

echo "=== 1. Ensure UI folders exist ==="

mkdir -p frontend-worldclass-ui/data frontend-worldclass-ui/assets frontend-worldclass-ui/cybersoc-classic frontend-worldclass-ui/cybersoc-management

echo
echo "=== 2. Create operational UI views for alert lifecycle, assets, settings, and modules ==="

$COMPOSE_BASE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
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
    greatest(1, least(coalesce(p_limit, 20), 500))
  )
  into result;

  return coalesce(result, '[]'::jsonb);

exception when others then
  return jsonb_build_array(jsonb_build_object('_error', SQLERRM, 'view', p_view));
end;
$$;

create or replace view vw_ui_alert_lifecycle as
select
  id,
  title,
  severity,
  status,
  source,
  created_at,
  rule_id,
  mitre_tactic,
  mitre_technique,
  case
    when lower(coalesce(status,'')) in ('new','open') then 'open'
    when lower(coalesce(status,'')) in ('triaged','assigned') then 'triaged'
    when lower(coalesce(status,'')) in ('investigating','in_progress') then 'investigating'
    when lower(coalesce(status,'')) in ('contained','mitigated') then 'contained'
    when lower(coalesce(status,'')) in ('resolved','closed') then 'resolved'
    when lower(coalesce(status,'')) in ('false_positive','suppressed') then 'suppressed'
    else 'open'
  end as lifecycle_stage,
  left(coalesce(description,''), 700) as description
from alerts
order by created_at desc;

create or replace view vw_ui_alert_lifecycle_summary as
select
  lifecycle_stage,
  severity,
  count(*) as alert_count,
  max(created_at) as last_seen
from vw_ui_alert_lifecycle
group by lifecycle_stage, severity
order by
  case lifecycle_stage
    when 'open' then 1
    when 'triaged' then 2
    when 'investigating' then 3
    when 'contained' then 4
    when 'resolved' then 5
    when 'suppressed' then 6
    else 7
  end,
  case severity
    when 'critical' then 1
    when 'high' then 2
    when 'medium' then 3
    when 'low' then 4
    else 5
  end;

do $$
begin
  drop view if exists vw_ui_asset_inventory;

  if to_regclass('public.vw_log_source_ingestion_health') is not null then
    execute $v$
      create view vw_ui_asset_inventory as
      select
        'ASSET-' || md5(coalesce(l.source_ip,'') || ':' || coalesce(l.source_name,'')) as id,
        l.source_name as asset_name,
        l.source_ip as asset_ip,
        l.source_type as asset_type,
        coalesce(l.owner_department,'unassigned') as owner_team,
        coalesce(l.criticality,'medium') as criticality,
        coalesce(l.parser_status,'unknown') as parser_status,
        coalesce(l.onboarding_status,'unknown') as onboarding_status,
        coalesce(h.events_24h,0) as events_24h,
        coalesce(h.parsed_events_24h,0) as parsed_events_24h,
        h.latest_event_seen,
        coalesce(h.ingestion_status,'unknown') as health_status,
        'log_source_register + ingestion_health' as data_source
      from log_source_register l
      left join vw_log_source_ingestion_health h on h.source_ip = l.source_ip
      order by
        case coalesce(l.criticality,'medium')
          when 'critical' then 1
          when 'high' then 2
          when 'medium' then 3
          when 'low' then 4
          else 5
        end,
        l.source_name
    $v$;
  else
    execute $v$
      create view vw_ui_asset_inventory as
      select
        'ASSET-' || md5(coalesce(source_ip,'') || ':' || coalesce(source_name,'')) as id,
        source_name as asset_name,
        source_ip as asset_ip,
        source_type as asset_type,
        coalesce(owner_department,'unassigned') as owner_team,
        coalesce(criticality,'medium') as criticality,
        coalesce(parser_status,'unknown') as parser_status,
        coalesce(onboarding_status,'unknown') as onboarding_status,
        0::integer as events_24h,
        0::integer as parsed_events_24h,
        null::timestamptz as latest_event_seen,
        'unknown'::text as health_status,
        'log_source_register' as data_source
      from log_source_register
      order by source_name
    $v$;
  end if;
end $$;

create table if not exists soc_ui_settings_config (
  setting_key text primary key,
  setting_name text,
  setting_value text,
  setting_status text default 'configured',
  category text default 'general',
  description text,
  updated_at timestamptz default now()
);

truncate table soc_ui_settings_config;

insert into soc_ui_settings_config (
  setting_key,
  setting_name,
  setting_value,
  setting_status,
  category,
  description,
  updated_at
)
values
(
  'ui_mode',
  'UI mode',
  'single unified production UI',
  'active',
  'frontend',
  'Root / is the production CyberSOC UI. Classic UI is fallback only.',
  now()
),
(
  'ui_refresh',
  'UI data refresh',
  '5 minutes',
  'active',
  'frontend',
  'Cron refreshes frontend JSON cache every five minutes.',
  now()
),
(
  'grafana_url',
  'Grafana drill-down',
  'http://10.50.35.186:3002',
  'active',
  'dashboards',
  'Grafana remains drill-down analytics, not the primary UI.',
  now()
),
(
  'wazuh_manager',
  'Wazuh manager',
  '10.50.35.186 ports 1514/1515/55000',
  'configured',
  'wazuh',
  'Wazuh should be used for endpoint/server/AD agent telemetry. API credentials are not exposed in frontend.',
  now()
),
(
  'soar_mode',
  'SOAR enforcement mode',
  'export-only / approval-controlled',
  'guarded',
  'soar',
  'Direct firewall/WAF enforcement must remain disabled unless approved backend workflow exists.',
  now()
),
(
  'retention',
  'Log retention policy',
  coalesce((select retention_days::text || ' days' from soc_retention_policy where id = 'RETENTION-THREAT-EVENTS' limit 1), 'not configured'),
  case when exists (select 1 from soc_retention_policy where id = 'RETENTION-THREAT-EVENTS') then 'configured' else 'missing' end,
  'retention',
  'Threat event retention policy used by purge jobs.',
  now()
),
(
  'asset_source',
  'Asset inventory source',
  'log_source_register + endpoint/source views',
  'active',
  'assets',
  'Asset management is built from log source register, endpoint visibility, and onboarding data.',
  now()
),
(
  'alert_lifecycle',
  'Alert lifecycle',
  'open -> triaged -> investigating -> contained -> resolved/suppressed',
  'active',
  'alerts',
  'Frontend shows lifecycle stage. Mutating lifecycle transitions require backend workflow.',
  now()
);

create table if not exists soc_ui_module_catalog (
  module_id text primary key,
  module_name text not null,
  category text not null,
  route_hash text not null,
  source_view text,
  detail_view text,
  grafana_uid text,
  operational_status text default 'active',
  description text,
  updated_at timestamptz default now()
);

truncate table soc_ui_module_catalog;

insert into soc_ui_module_catalog (
  module_id,
  module_name,
  category,
  route_hash,
  source_view,
  detail_view,
  grafana_uid,
  operational_status,
  description,
  updated_at
)
values
('executive_pulse','Executive Pulse','Mission','#executive_pulse','vw_executive_soc_kpis','vw_soc_maturity_scorecard','cybersoc-executive-scorecard','active','Executive posture and mission health.',now()),
('command_center','Command Center','Mission','#command_center','vw_day21_steady_state_score','vw_sla_monitoring_queue','cybersoc-executive-overview','active','SOC mission control and operations.',now()),
('alert_lifecycle','Alert Lifecycle','Mission','#alert_lifecycle','vw_ui_alert_lifecycle_summary','vw_ui_alert_lifecycle','cybersoc-live-events-alerts','active','Full alert lifecycle from open to resolved/suppressed.',now()),
('asset_management','Asset Management','Telemetry','#asset_management','vw_ui_asset_inventory','vw_ui_asset_inventory','cybersoc-integration-health','active','Asset and log source inventory.',now()),
('settings_configuration','Settings and Configuration','Platform','#settings_configuration','soc_ui_settings_config','soc_ui_settings_config','cybersoc-day29-performance','active','Production UI, retention, Wazuh, Grafana, SOAR, and platform settings.',now()),
('integrations_sources','Integrations and Sources','Telemetry','#integrations_sources','vw_log_source_ingestion_health','vw_log_source_ingestion_health','cybersoc-integration-health','active','Source health and integrations.',now()),
('parser_data_quality','Parser and Data Quality','Telemetry','#parser_data_quality','vw_day25_data_quality_score','vw_data_quality_by_source','cybersoc-day25-data-quality','active','Parser and normalization quality.',now()),
('detection_engineering','Detection QA and MITRE','Detection','#detection_engineering','vw_day24_detection_qa_score','vw_detection_qa_latest_results','cybersoc-day24-detection-engineering-qa','active','Detection QA, MITRE, findings.',now()),
('threat_hunting','Threat Hunting','Detection','#threat_hunting','vw_mitre_coverage_summary','vw_mitre_coverage_detail','cybersoc-day24-detection-engineering-qa','active','MITRE-driven hunt planning and evidence.',now()),
('wazuh_endpoint_identity','Wazuh Endpoint and Identity','Endpoint','#wazuh_endpoint_identity','vw_endpoint_visibility','vw_endpoint_visibility','cybersoc-endpoint-visibility','active','Wazuh, AD, endpoint onboarding, identity telemetry.',now()),
('vulnerability_posture','Vulnerability and Posture','Risk','#vulnerability_posture','vw_vulnerability_kpis','vw_critical_vulnerability_queue','cybersoc-vulnerability-risk','active','Vulnerability and exposure risk.',now()),
('threat_intel','Threat Intelligence','Risk','#threat_intel','vw_ti_kpis','vw_ioc_match_summary','cybersoc-threat-intelligence','active','IOC lifecycle and matches.',now()),
('soar_response','SOAR and Response','Response','#soar_response','vw_soar_kpis','vw_soar_recommendation_queue','cybersoc-soar-automation','active','SOAR recommendations and export-only containment.',now()),
('governance','Governance and Signoffs','Governance','#governance','vw_phase22_governance_score','vw_management_signoff_queue','cybersoc-phase22-governance','active','Governance cadence, signoffs, audit.',now()),
('compliance','Compliance Evidence','Governance','#compliance','vw_day26_compliance_score','vw_compliance_gap_queue','cybersoc-day26-compliance','active','Compliance controls, gaps, evidence, regulator reports.',now()),
('executive_pack','Executive Pack','Governance','#executive_pack','vw_day27_executive_pack_score','vw_management_decision_queue','cybersoc-day27-exec-pack','active','Executive management pack, SLA scorecards, decisions.',now()),
('dr_resilience','DR Resilience','Platform','#dr_resilience','vw_day28_dr_resilience_score','vw_dr_action_queue','cybersoc-day28-dr','active','Backup restore drill, RTO/RPO, resilience.',now()),
('performance_capacity','Performance and Capacity','Platform','#performance_capacity','vw_day29_performance_score','vw_performance_action_queue','cybersoc-day29-performance','active','API latency, retention, DB health, capacity.',now()),
('reports_evidence','Reports and Evidence','Platform','#reports_evidence','vw_regulator_report_queue','vw_regulator_report_queue','cybersoc-day26-compliance','active','Reports and evidence references.',now());

select 'UI operational views and module catalog created' as status;
SQL

echo
echo "=== 3. Create UI operational extension data publisher ==="

cat > publish-ui-operational-extensions.sh <<'PUBLISH'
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

echo "Publishing CyberSOC operational UI extensions..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > frontend-worldclass-ui/data/ui-ops.json
select jsonb_pretty(
  jsonb_build_object(
    'generatedAt', now(),
    'mode', 'interactive_operational_extensions',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id','alert_lifecycle',
        'order',3,
        'category','Mission',
        'title','Alert Lifecycle',
        'subtitle','Open, triaged, investigating, contained, resolved, and suppressed alert stages.',
        'icon','alert_lifecycle',
        'grafanaUid','cybersoc-live-events-alerts',
        'scoreView','vw_ui_alert_lifecycle_summary',
        'score',jsonb_build_object(
          'open', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='open'),0),
          'triaged', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='triaged'),0),
          'investigating', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='investigating'),0),
          'contained', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='contained'),0),
          'resolved', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='resolved'),0),
          'suppressed', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='suppressed'),0),
          'criticalOpen', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='open' and severity='critical'),0),
          'highOpen', coalesce((select count(*) from vw_ui_alert_lifecycle where lifecycle_stage='open' and severity='high'),0)
        ),
        'detailView','vw_ui_alert_lifecycle',
        'rows',cybersoc_ui_view_rows('vw_ui_alert_lifecycle',100),
        'summaryRows',cybersoc_ui_view_rows('vw_ui_alert_lifecycle_summary',50),
        'nextActions',jsonb_build_array(
          'Open alert details',
          'Triage owner assignment through backend workflow',
          'Escalate critical/high alerts',
          'Close or suppress only after approval'
        )
      ),

      jsonb_build_object(
        'id','asset_management',
        'order',6,
        'category','Telemetry',
        'title','Asset Management',
        'subtitle','Production asset and log-source inventory from registered sources, endpoint visibility, and onboarding data.',
        'icon','assets',
        'grafanaUid','cybersoc-integration-health',
        'scoreView','vw_ui_asset_inventory',
        'score',jsonb_build_object(
          'totalAssets', coalesce((select count(*) from vw_ui_asset_inventory),0),
          'criticalAssets', coalesce((select count(*) from vw_ui_asset_inventory where criticality='critical'),0),
          'activeAssets', coalesce((select count(*) from vw_ui_asset_inventory where health_status='active'),0),
          'staleOrNoEventAssets', coalesce((select count(*) from vw_ui_asset_inventory where health_status in ('stale','no_events','unknown')),0),
          'firewallAssets', coalesce((select count(*) from vw_ui_asset_inventory where asset_type in ('firewall','fortianalyzer')),0),
          'wafAssets', coalesce((select count(*) from vw_ui_asset_inventory where asset_type='waf'),0)
        ),
        'detailView','vw_ui_asset_inventory',
        'rows',cybersoc_ui_view_rows('vw_ui_asset_inventory',100),
        'nextActions',jsonb_build_array(
          'Review stale critical assets',
          'Add missing business owner',
          'Validate parser and onboarding status',
          'Link assets to rollout waves'
        )
      ),

      jsonb_build_object(
        'id','settings_configuration',
        'order',99,
        'category','Platform',
        'title','Settings and Configuration',
        'subtitle','Production settings, retention, Wazuh, Grafana, SOAR mode, UI refresh, and operational guardrails.',
        'icon','settings',
        'grafanaUid','cybersoc-day29-performance',
        'scoreView','soc_ui_settings_config',
        'score',jsonb_build_object(
          'settings', coalesce((select count(*) from soc_ui_settings_config),0),
          'activeSettings', coalesce((select count(*) from soc_ui_settings_config where setting_status in ('active','configured','guarded')),0),
          'missingSettings', coalesce((select count(*) from soc_ui_settings_config where setting_status='missing'),0),
          'uiMode', 'single unified production UI'
        ),
        'detailView','soc_ui_settings_config',
        'rows',cybersoc_ui_view_rows('soc_ui_settings_config',100),
        'nextActions',jsonb_build_array(
          'Review retention policy',
          'Confirm Wazuh onboarding',
          'Confirm Grafana drill-down',
          'Keep SOAR export-only until approved'
        )
      ),

      jsonb_build_object(
        'id','module_catalog',
        'order',100,
        'category','Platform',
        'title','Module Catalog',
        'subtitle','All production modules, source views, detail views, Grafana drill-downs, and operational status.',
        'icon','catalog',
        'grafanaUid','cybersoc-day27-exec-pack',
        'scoreView','soc_ui_module_catalog',
        'score',jsonb_build_object(
          'modules', coalesce((select count(*) from soc_ui_module_catalog),0),
          'activeModules', coalesce((select count(*) from soc_ui_module_catalog where operational_status='active'),0)
        ),
        'detailView','soc_ui_module_catalog',
        'rows',cybersoc_ui_view_rows('soc_ui_module_catalog',200),
        'nextActions',jsonb_build_array(
          'Use module links to navigate',
          'Verify every source view',
          'Open Grafana drill-down per module'
        )
      )
    )
  )
);
SQL

python3 -m json.tool frontend-worldclass-ui/data/ui-ops.json >/tmp/ui-ops-valid.json
mv /tmp/ui-ops-valid.json frontend-worldclass-ui/data/ui-ops.json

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
                    "name": p.name,
                    "path": str(p),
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
        inspect = subprocess.run(["docker", "inspect", name], capture_output=True, text=True)
        if inspect.returncode == 0:
            data = json.loads(inspect.stdout)[0]
            state = data.get("State", {})
            ports = data.get("NetworkSettings", {}).get("Ports", {}) or {}
            item["exists"] = True
            item["running"] = bool(state.get("Running"))
            item["status"] = state.get("Status", "unknown")
            item["health"] = (state.get("Health") or {}).get("Status", "none")
            item["ports"] = ", ".join(sorted([str(k) for k in ports.keys()]))
    except Exception as e:
        item["error"] = str(e)

    items.append(item)

print(json.dumps({
    "generatedAt": datetime.now(timezone.utc).isoformat(),
    "source": "docker inspect",
    "note": "This is container-level Wazuh/platform state. Wazuh API agent inventory requires configured API integration.",
    "items": items
}, indent=2))
PY

echo "Operational UI extensions published:"
ls -lh frontend-worldclass-ui/data/ui-ops.json frontend-worldclass-ui/data/reports-index.json frontend-worldclass-ui/data/wazuh-status.json
PUBLISH

chmod +x publish-ui-operational-extensions.sh

echo
echo "=== 4. Publish extension data now ==="

./publish-ui-operational-extensions.sh

echo
echo "=== 5. Replace root UI with interactive module workspace ==="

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
      font-family:Inter,Segoe UI,Roboto,Arial,sans-serif;
      overflow-x:hidden;
    }

    .layout {
      display:grid;
      grid-template-columns:300px 1fr;
      min-height:100vh;
    }

    .sidebar {
      position:sticky;
      top:0;
      height:100vh;
      overflow:auto;
      background:rgba(6,10,22,.95);
      border-right:1px solid var(--line);
      padding:18px;
      backdrop-filter:blur(14px);
    }

    .brand {
      display:flex;
      gap:12px;
      align-items:center;
      margin-bottom:18px;
    }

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

    .brand h1 {
      margin:0;
      font-size:18px;
      letter-spacing:.02em;
    }

    .brand p {
      margin:2px 0 0;
      color:var(--muted);
      font-size:12px;
    }

    .nav-title {
      margin:18px 0 8px;
      color:var(--muted);
      text-transform:uppercase;
      letter-spacing:.18em;
      font-size:11px;
      font-weight:800;
    }

    .nav a {
      display:flex;
      align-items:center;
      justify-content:space-between;
      color:#dbeafe;
      text-decoration:none;
      padding:10px 12px;
      border-radius:12px;
      border:1px solid transparent;
      margin-bottom:6px;
      font-size:13px;
      cursor:pointer;
    }

    .nav a:hover,
    .nav a.active {
      background:rgba(34,211,238,.08);
      border-color:rgba(34,211,238,.20);
      color:var(--cyan);
    }

    .main {
      padding:22px;
      max-width:1800px;
      width:100%;
    }

    .topbar {
      display:flex;
      justify-content:space-between;
      align-items:center;
      gap:16px;
      margin-bottom:18px;
    }

    .top-title h2 {
      margin:0;
      font-size:30px;
      letter-spacing:-.03em;
    }

    .top-title p {
      margin:5px 0 0;
      color:var(--muted);
      font-size:13px;
    }

    .top-actions,
    .section-actions {
      display:flex;
      gap:10px;
      flex-wrap:wrap;
      align-items:center;
    }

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

    .btn.danger {
      border-color:rgba(239,68,68,.35);
      color:#fecaca;
      background:rgba(127,29,29,.25);
    }

    .btn.disabled,
    .btn:disabled {
      opacity:.45;
      cursor:not-allowed;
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
      grid-template-columns:repeat(8,minmax(0,1fr));
      gap:10px;
      margin-top:16px;
    }

    .mission-pill {
      border:1px solid rgba(255,255,255,.08);
      background:rgba(255,255,255,.035);
      border-radius:15px;
      padding:12px;
      min-height:76px;
      cursor:pointer;
    }

    .mission-pill .name {
      color:var(--muted);
      font-size:11px;
      text-transform:uppercase;
      letter-spacing:.08em;
    }

    .mission-pill .value {
      margin-top:6px;
      font-size:20px;
      font-weight:900;
      overflow-wrap:anywhere;
    }

    .filters {
      display:flex;
      gap:10px;
      flex-wrap:wrap;
      margin-top:16px;
    }

    .filters input,
    .filters select {
      background:rgba(255,255,255,.05);
      border:1px solid var(--line);
      color:var(--text);
      border-radius:12px;
      padding:10px 12px;
      min-width:230px;
    }

    .grid {
      display:grid;
      grid-template-columns:repeat(12,minmax(0,1fr));
      gap:16px;
    }

    .summary-card,
    .workspace,
    .drawer {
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
      cursor:pointer;
    }

    .summary-card:hover {
      transform:translateY(-3px);
      border-color:rgba(34,211,238,.30);
    }

    .workspace {
      margin-top:16px;
    }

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

    h3 {
      margin:10px 0 8px;
      font-size:18px;
    }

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

    .metric .label {
      color:var(--muted);
      font-size:11px;
      text-transform:uppercase;
      letter-spacing:.08em;
    }

    .metric .num {
      margin-top:7px;
      font-weight:900;
      font-size:22px;
      overflow-wrap:anywhere;
    }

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

    table {
      width:100%;
      border-collapse:collapse;
      font-size:12px;
      margin-top:14px;
    }

    th,td {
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

    tr {
      cursor:pointer;
    }

    tr:hover td {
      background:rgba(34,211,238,.04);
    }

    td {
      color:#dbeafe;
      max-width:320px;
      overflow-wrap:anywhere;
    }

    .kanban {
      display:grid;
      grid-template-columns:repeat(6,minmax(0,1fr));
      gap:12px;
      margin-top:16px;
    }

    .kanban-col {
      background:rgba(2,6,23,.42);
      border:1px solid rgba(255,255,255,.08);
      border-radius:16px;
      padding:12px;
      min-height:180px;
    }

    .kanban-col h4 {
      margin:0 0 10px;
      color:var(--cyan);
      font-size:13px;
      text-transform:uppercase;
      letter-spacing:.08em;
    }

    .mini-card {
      background:rgba(255,255,255,.04);
      border:1px solid rgba(255,255,255,.075);
      border-radius:12px;
      padding:10px;
      margin-bottom:8px;
      cursor:pointer;
    }

    .mini-card:hover {
      border-color:rgba(34,211,238,.30);
    }

    .drawer-backdrop {
      position:fixed;
      inset:0;
      background:rgba(0,0,0,.55);
      display:none;
      z-index:100;
    }

    .drawer-panel {
      position:fixed;
      right:0;
      top:0;
      width:min(720px,100vw);
      height:100vh;
      overflow:auto;
      background:#0b1224;
      border-left:1px solid var(--line);
      box-shadow:-25px 0 80px rgba(0,0,0,.45);
      padding:22px;
    }

    .drawer-backdrop.open {
      display:block;
    }

    .codebox {
      background:#020617;
      border:1px solid rgba(255,255,255,.10);
      border-radius:12px;
      padding:12px;
      color:#bfdbfe;
      overflow:auto;
      white-space:pre-wrap;
      font-size:12px;
    }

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

    .mobile-bottom a {
      color:#dbeafe;
      text-decoration:none;
      font-size:11px;
      padding:8px;
    }

    @media (max-width:1300px) {
      .summary-card { grid-column:span 4; }
      .mission-row { grid-template-columns:repeat(4,1fr); }
      .kanban { grid-template-columns:repeat(3,1fr); }
    }

    @media (max-width:980px) {
      .layout { grid-template-columns:1fr; }
      .sidebar { display:none; }
      .main { padding:14px; padding-bottom:80px; }
      .topbar { flex-direction:column; align-items:flex-start; }
      .summary-card { grid-column:span 12; }
      .metric-grid { grid-template-columns:1fr 1fr; }
      .mission-row { grid-template-columns:repeat(2,1fr); }
      .kanban { grid-template-columns:1fr; }
      .mobile-bottom { display:flex; }
    }

    @media (max-width:640px) {
      .metric-grid { grid-template-columns:1fr; }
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

    <div id="sideNav"></div>
  </aside>

  <main class="main">
    <div class="topbar">
      <div class="top-title">
        <h2>CyberSOC Unified Operations Center</h2>
        <p>Interactive production console for alerts, assets, settings, telemetry, detection, response, governance, and platform operations.</p>
      </div>
      <div class="top-actions">
        <a class="btn primary" id="grafanaTop" target="_blank">Open Grafana</a>
        <a class="btn" href="/cybersoc-classic/">Classic Fallback</a>
        <a class="btn" href="/cybersoc-data/worldclass-ui.json" target="_blank">Live JSON</a>
        <button class="btn" onclick="refreshAll()">Refresh</button>
      </div>
    </div>

    <section class="mission" id="top">
      <span class="tag">Live Production Console</span>
      <h3 id="workspaceTitle">Mission Overview</h3>
      <p class="muted small" id="generatedAt">Loading...</p>

      <div class="mission-row" id="missionRow"></div>

      <div class="filters">
        <input id="searchBox" placeholder="Search modules, rows, views, owners, IPs, status...">
        <select id="categoryFilter"><option value="">All categories</option></select>
        <select id="stateFilter">
          <option value="">All states</option>
          <option value="attention">Attention only</option>
          <option value="healthy">Healthy only</option>
        </select>
      </div>
    </section>

    <section class="banner" id="criticalBanner">
      <div>
        <strong><span class="pulse-dot"></span> Priority Operations Feed</strong>
        <div class="muted small" id="priorityText">Loading alert and operations state...</div>
      </div>
      <button class="btn" onclick="openModule('alert_lifecycle')">Open Alert Lifecycle</button>
    </section>

    <section class="grid" id="summaryGrid"></section>
    <section id="workspaceContainer"></section>
  </main>
</div>

<nav class="mobile-bottom">
  <a href="#executive_pulse">Pulse</a>
  <a href="#alert_lifecycle">Alerts</a>
  <a href="#asset_management">Assets</a>
  <a href="#settings_configuration">Settings</a>
  <a href="#performance_capacity">Platform</a>
</nav>

<div class="drawer-backdrop" id="drawerBackdrop" onclick="closeDrawer(event)">
  <div class="drawer-panel" onclick="event.stopPropagation()">
    <div class="topbar">
      <div>
        <span class="tag" id="drawerTag">Details</span>
        <h3 id="drawerTitle">Details</h3>
      </div>
      <button class="btn" onclick="closeDrawer()">Close</button>
    </div>
    <div id="drawerContent"></div>
  </div>
</div>

<script>
const BASE_URL = "/cybersoc-data/worldclass-ui.json?v=" + Date.now();
const OPS_URL = "/cybersoc-data/ui-ops.json?v=" + Date.now();
const WAZUH_URL = "/cybersoc-data/wazuh-status.json?v=" + Date.now();
const REPORTS_URL = "/cybersoc-data/reports-index.json?v=" + Date.now();

let BASE = null;
let OPS = null;
let WAZUH = null;
let REPORTS = null;
let SECTIONS = [];
let ACTIVE = null;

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
  if (typeof v === "object") return JSON.stringify(v).slice(0,220);
  return String(v).slice(0,220);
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

function uniqueSections(baseSections, opsSections) {
  const map = new Map();

  [...(baseSections || []), ...(opsSections || [])].forEach(s => {
    if (!s || !s.id) return;
    map.set(s.id, s);
  });

  return Array.from(map.values()).sort((a,b) => (a.order || 999) - (b.order || 999));
}

function openModule(id) {
  const section = SECTIONS.find(s => s.id === id);
  if (!section) return;

  ACTIVE = section;
  location.hash = id;
  renderWorkspace(section);
  updateNav();
  window.scrollTo({top:0, behavior:"smooth"});
}

function refreshAll() {
  location.reload();
}

function closeDrawer(e) {
  if (e && e.target && e.target.id !== "drawerBackdrop") return;
  document.getElementById("drawerBackdrop").classList.remove("open");
}

function openDrawer(title, tag, data) {
  document.getElementById("drawerTitle").textContent = title;
  document.getElementById("drawerTag").textContent = tag;
  document.getElementById("drawerContent").innerHTML = renderObject(data);
  document.getElementById("drawerBackdrop").classList.add("open");
}

function openAction(section, action) {
  const commandHint = {
    "Alert Lifecycle": "./promote-enriched-alerts-locked.sh && ./generate-shift-handover-report.sh",
    "Asset Management": "./validate-rollout-wave.sh WAVE-01-CRITICAL-NETWORK && ./collect-rollout-evidence.sh ITEM-ID",
    "Settings and Configuration": "./verify-retention-performance.sh && ./measure-api-latency.sh",
    "SOAR": "./generate-soar-recommendations.sh && ./create-soar-executions.sh",
    "Compliance": "./collect-compliance-evidence.sh && ./generate-regulator-ready-report.sh",
    "DR": "./run-backup-restore-drill.sh && ./generate-dr-readiness-report.sh"
  };

  openDrawer("Safe Action", "Approval Required", {
    module: section.title,
    requestedAction: action,
    status: "read_only_frontend",
    reason: "This frontend is intentionally not allowed to execute shell scripts or direct containment actions.",
    backendRequirement: "Create or enable an approved backend workflow endpoint before making this action executable.",
    suggestedServerCommand: commandHint[section.title] || "Use the server-side approved script for this workflow.",
    dataSource: section.detailView || section.scoreView
  });
}

function renderObject(obj) {
  return '<div class="codebox">' + esc(JSON.stringify(obj, null, 2)) + '</div>';
}

function renderMetrics(section, limit=12) {
  const cls = stateOf(section);
  const entries = metricEntries(section.score, limit);

  if (!entries.length) {
    return '<p class="muted small">No score metrics available.</p>';
  }

  return '<div class="metric-grid">' + entries.map(([k,v]) => `
    <div class="metric" onclick='openDrawer("${esc(k)}","Metric",{ "metric": ${JSON.stringify(k)}, "value": ${JSON.stringify(v)}, "source": ${JSON.stringify(section.scoreView || "")} })'>
      <div class="label">${esc(k)}</div>
      <div class="num status-${cls}">${esc(display(v))}</div>
    </div>
  `).join("") + '</div>';
}

function renderTable(rows, section) {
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

  const keys = Object.keys(first).slice(0,10);

  const head = keys.map(k => "<th>" + esc(k) + "</th>").join("");
  const body = rows.slice(0,40).map((row, idx) => {
    return "<tr onclick='openDrawer(\"" + esc(section.title) + " row " + (idx+1) + "\",\"Row Details\"," + esc(JSON.stringify(row)) + ")'>" +
      keys.map(k => "<td>" + esc(display(row[k])) + "</td>").join("") +
      "</tr>";
  }).join("");

  return "<table><thead><tr>" + head + "</tr></thead><tbody>" + body + "</tbody></table>";
}

function renderKanban(section) {
  const rows = Array.isArray(section.rows) ? section.rows : [];
  const stages = ["open","triaged","investigating","contained","resolved","suppressed"];

  return `
    <div class="kanban">
      ${stages.map(stage => {
        const items = rows.filter(r => (r.lifecycle_stage || "").toLowerCase() === stage).slice(0,8);
        return `
          <div class="kanban-col">
            <h4>${esc(stage)}</h4>
            ${items.length ? items.map(item => `
              <div class="mini-card" onclick='openDrawer("Alert: ${esc(item.title || item.id)}","${esc(stage)}",${esc(JSON.stringify(item))})'>
                <div><strong>${esc(item.title || item.id)}</strong></div>
                <div class="muted small">${esc(item.severity || "-")} | ${esc(item.source || "-")}</div>
                <div class="muted small">${esc(item.rule_id || "-")} | ${esc(item.created_at || "-")}</div>
              </div>
            `).join("") : '<p class="muted small">No alerts in this stage.</p>'}
          </div>
        `;
      }).join("")}
    </div>
  `;
}

function renderSettings(section) {
  const rows = Array.isArray(section.rows) ? section.rows : [];

  return `
    <div class="metric-grid">
      ${rows.slice(0,8).map(r => `
        <div class="metric" onclick='openDrawer("Setting: ${esc(r.setting_name || r.setting_key)}","Configuration",${esc(JSON.stringify(r))})'>
          <div class="label">${esc(r.category || "setting")}</div>
          <div class="num">${esc(r.setting_name || r.setting_key)}</div>
          <p class="muted small">${esc(r.setting_value || "-")}</p>
          <span class="tag">${esc(r.setting_status || "unknown")}</span>
        </div>
      `).join("")}
    </div>

    <div class="section-actions">
      <button class="btn" onclick='openAction(${JSON.stringify(section)},"Verify retention")'>Verify Retention</button>
      <button class="btn" onclick='openAction(${JSON.stringify(section)},"Measure API latency")'>Measure API Latency</button>
      <button class="btn" onclick='openAction(${JSON.stringify(section)},"Review Wazuh configuration")'>Review Wazuh</button>
      <button class="btn disabled" disabled>Direct backend config editing not enabled</button>
    </div>
  `;
}

function renderAssets(section) {
  const rows = Array.isArray(section.rows) ? section.rows : [];

  const stale = rows.filter(r => ["stale","no_events","unknown"].includes((r.health_status || "").toLowerCase())).slice(0,8);
  const critical = rows.filter(r => (r.criticality || "").toLowerCase() === "critical").slice(0,8);

  return `
    <div class="metric-grid">
      <div class="metric"><div class="label">Critical assets</div><div class="num status-warn">${critical.length}</div></div>
      <div class="metric"><div class="label">Stale/no event sample</div><div class="num status-bad">${stale.length}</div></div>
      <div class="metric"><div class="label">Inventory rows</div><div class="num status-info">${rows.length}</div></div>
      <div class="metric"><div class="label">Source</div><div class="num">Live Register</div></div>
    </div>

    <div class="section-actions">
      <button class="btn" onclick='openAction(${JSON.stringify(section)},"Validate rollout wave")'>Validate Rollout Wave</button>
      <button class="btn" onclick='openAction(${JSON.stringify(section)},"Collect asset evidence")'>Collect Evidence</button>
      <button class="btn disabled" disabled>Add Asset requires backend workflow</button>
    </div>
  `;
}

function renderWazuhBlock() {
  if (!WAZUH || !Array.isArray(WAZUH.items)) {
    return '<p class="muted small">Wazuh/container status file unavailable.</p>';
  }

  const items = WAZUH.items;

  return `
    <h3>Wazuh and Platform Runtime</h3>
    <table>
      <thead><tr><th>Name</th><th>Running</th><th>Status</th><th>Health</th><th>Ports</th></tr></thead>
      <tbody>
        ${items.map(i => `
          <tr onclick='openDrawer("Container: ${esc(i.name)}","Runtime",${esc(JSON.stringify(i))})'>
            <td>${esc(i.name)}</td>
            <td>${esc(display(i.running))}</td>
            <td>${esc(i.status)}</td>
            <td>${esc(i.health)}</td>
            <td>${esc(i.ports)}</td>
          </tr>
        `).join("")}
      </tbody>
    </table>
    <p class="muted small">Agent inventory is shown only where Wazuh API or endpoint views provide real data. No fake agent counts are displayed.</p>
  `;
}

function renderReportsBlock() {
  if (!REPORTS || !Array.isArray(REPORTS.items)) {
    return '<p class="muted small">Reports index unavailable.</p>';
  }

  const rows = REPORTS.items.slice(0,40);

  return `
    <h3>Latest Evidence and Reports</h3>
    <table>
      <thead><tr><th>Name</th><th>Category</th><th>Size</th><th>Modified</th><th>Path</th></tr></thead>
      <tbody>
        ${rows.map(r => `
          <tr onclick='openDrawer("Report: ${esc(r.name)}","Report Reference",${esc(JSON.stringify(r))})'>
            <td>${esc(r.name)}</td>
            <td>${esc(r.category)}</td>
            <td>${esc(r.sizeBytes)}</td>
            <td>${esc(r.modifiedAt)}</td>
            <td>${esc(r.path)}</td>
          </tr>
        `).join("")}
      </tbody>
    </table>
  `;
}

function renderWorkspace(section) {
  const cls = stateOf(section);

  let special = "";

  if (section.id === "alert_lifecycle") {
    special += renderKanban(section);
  }

  if (section.id === "asset_management") {
    special += renderAssets(section);
  }

  if (section.id === "settings_configuration") {
    special += renderSettings(section);
  }

  if (section.id === "wazuh_endpoint_identity") {
    special += renderWazuhBlock();
  }

  if (section.id === "reports_evidence") {
    special += renderReportsBlock();
  }

  document.getElementById("workspaceTitle").textContent = section.title;

  document.getElementById("workspaceContainer").innerHTML = `
    <article class="workspace searchable" id="${esc(section.id)}">
      <span class="tag">${esc(section.category || "CyberSOC")}</span>
      <h3>${esc(section.title)}</h3>
      <p class="muted">${esc(section.subtitle || "")}</p>

      <div class="section-actions">
        <span class="tag">State: ${esc(cls)}</span>
        <span class="tag">Score: ${esc(section.scoreView || "-")}</span>
        <span class="tag">Detail: ${esc(section.detailView || "-")}</span>
        <span class="tag">Generated: ${esc((OPS && OPS.generatedAt) || (BASE && BASE.generatedAt) || "-")}</span>
      </div>

      ${renderMetrics(section, 12)}

      <div class="section-actions">
        ${(section.nextActions || []).map(a => `<button class="btn" onclick='openAction(${JSON.stringify(section)},"${esc(a)}")'>${esc(a)}</button>`).join("")}
      </div>

      <div class="section-actions">
        <a class="btn primary" href="${grafanaUrl(section.grafanaUid)}" target="_blank">Open Grafana Drill-Down</a>
        <button class="btn" onclick='openDrawer("Source provenance","${esc(section.title)}",${JSON.stringify({
          scoreView: section.scoreView,
          detailView: section.detailView,
          grafanaUid: section.grafanaUid,
          generatedAt: (OPS && OPS.generatedAt) || (BASE && BASE.generatedAt)
        })})'>Source / Freshness</button>
        <a class="btn" href="/cybersoc-data/ui-ops.json" target="_blank">Operational JSON</a>
      </div>

      ${special}

      ${renderTable(section.rows, section)}
    </article>
  `;
}

function renderSummaryCard(section) {
  const cls = stateOf(section);
  const m = metricEntries(section.score,1)[0] || ["status", cls === "ok" ? "Healthy" : "Review"];

  return `
    <article class="summary-card searchable-card" data-id="${esc(section.id)}" data-category="${esc(section.category)}" data-state="${cls}" data-search="${esc(JSON.stringify(section).toLowerCase())}" onclick="openModule('${esc(section.id)}')">
      <span class="tag">${esc(section.category || "CyberSOC")}</span>
      <h3>${esc(section.title)}</h3>
      <p class="muted small">${esc(section.subtitle || "")}</p>
      <div class="metric" style="margin-top:12px">
        <div class="label">${esc(m[0])}</div>
        <div class="num status-${cls}">${esc(display(m[1]))}</div>
      </div>
      <div class="section-actions">
        <button class="btn" onclick="event.stopPropagation();openModule('${esc(section.id)}')">Details</button>
        <a class="btn" onclick="event.stopPropagation()" href="${grafanaUrl(section.grafanaUid)}" target="_blank">Grafana</a>
      </div>
    </article>
  `;
}

function buildNav() {
  const groups = {};

  SECTIONS.forEach(s => {
    const cat = s.category || "CyberSOC";
    if (!groups[cat]) groups[cat] = [];
    groups[cat].push(s);
  });

  document.getElementById("sideNav").innerHTML = Object.entries(groups).map(([cat, items]) => `
    <div class="nav-title">${esc(cat)}</div>
    <nav class="nav">
      ${items.map(s => `<a data-module="${esc(s.id)}" onclick="openModule('${esc(s.id)}')"><span>${esc(s.title)}</span><span>${stateOf(s) === "ok" ? "●" : "!"}</span></a>`).join("")}
    </nav>
  `).join("");
}

function updateNav() {
  document.querySelectorAll("[data-module]").forEach(a => {
    a.classList.toggle("active", ACTIVE && a.dataset.module === ACTIVE.id);
  });
}

function renderOverview() {
  const visible = filteredSections();
  document.getElementById("summaryGrid").innerHTML = visible.map(renderSummaryCard).join("");
  document.getElementById("workspaceContainer").innerHTML = "";
  document.getElementById("workspaceTitle").textContent = "Mission Overview";
}

function filteredSections() {
  const q = (document.getElementById("searchBox").value || "").toLowerCase();
  const cat = document.getElementById("categoryFilter").value || "";
  const state = document.getElementById("stateFilter").value || "";

  return SECTIONS.filter(s => {
    const okQ = !q || JSON.stringify(s).toLowerCase().includes(q);
    const okC = !cat || s.category === cat;
    const st = stateOf(s);
    const okS = !state || (state === "attention" ? st !== "ok" : st === "ok");
    return okQ && okC && okS;
  });
}

function applyFilters() {
  if (ACTIVE) {
    renderOverview();
    ACTIVE = null;
    updateNav();
  } else {
    renderOverview();
  }
}

function renderMissionPills() {
  const wanted = [
    ["Alerts","alert_lifecycle"],
    ["Assets","asset_management"],
    ["Sources","integrations_sources"],
    ["Data Quality","parser_data_quality"],
    ["Detection QA","detection_engineering"],
    ["Wazuh","wazuh_endpoint_identity"],
    ["Compliance","compliance"],
    ["Settings","settings_configuration"]
  ];

  document.getElementById("missionRow").innerHTML = wanted.map(([name,id]) => {
    const s = SECTIONS.find(x => x.id === id);
    const cls = s ? stateOf(s) : "warn";
    const metric = s ? (metricEntries(s.score,1)[0] || ["status","-"]) : ["missing","-"];

    return `
      <div class="mission-pill" onclick="openModule('${esc(id)}')">
        <div class="name">${esc(name)}</div>
        <div class="value status-${cls}">${esc(display(metric[1]))}</div>
      </div>
    `;
  }).join("");
}

function priorityText() {
  const bad = SECTIONS.filter(s => stateOf(s) === "bad").length;
  const warn = SECTIONS.filter(s => stateOf(s) === "warn").length;

  if (bad > 0) return `${bad} workspace(s) require immediate attention and ${warn} workspace(s) have warnings.`;
  if (warn > 0) return `${warn} workspace(s) require review.`;
  return `All ${SECTIONS.length} workspaces are normal based on available data.`;
}

function buildCategoryFilter() {
  const cats = [...new Set(SECTIONS.map(s => s.category || "CyberSOC"))].sort();
  const select = document.getElementById("categoryFilter");

  cats.forEach(c => {
    const opt = document.createElement("option");
    opt.value = c;
    opt.textContent = c;
    select.appendChild(opt);
  });
}

async function fetchJson(url, fallback) {
  try {
    const res = await fetch(url, { cache:"no-store" });
    if (!res.ok) return fallback;
    return await res.json();
  } catch {
    return fallback;
  }
}

async function init() {
  BASE = await fetchJson("/cybersoc-data/worldclass-ui.json?v=" + Date.now(), {sections:[]});
  OPS = await fetchJson("/cybersoc-data/ui-ops.json?v=" + Date.now(), {sections:[]});
  WAZUH = await fetchJson("/cybersoc-data/wazuh-status.json?v=" + Date.now(), {items:[]});
  REPORTS = await fetchJson("/cybersoc-data/reports-index.json?v=" + Date.now(), {items:[]});

  const map = new Map();
  [...(BASE.sections || []), ...(OPS.sections || [])].forEach(s => {
    if (!s || !s.id) return;
    map.set(s.id, s);
  });

  SECTIONS = Array.from(map.values()).sort((a,b) => (a.order || 999) - (b.order || 999));

  document.getElementById("grafanaTop").href = grafanaUrl();
  document.getElementById("generatedAt").textContent =
    `Base generated: ${BASE.generatedAt || "unknown"} | Ops generated: ${OPS.generatedAt || "unknown"} | Click any module, row, card, or action.`;

  buildNav();
  buildCategoryFilter();
  renderMissionPills();
  document.getElementById("priorityText").textContent = priorityText();

  document.getElementById("searchBox").addEventListener("input", applyFilters);
  document.getElementById("categoryFilter").addEventListener("change", applyFilters);
  document.getElementById("stateFilter").addEventListener("change", applyFilters);

  const hash = (location.hash || "").replace("#","");
  if (hash && SECTIONS.find(s => s.id === hash)) {
    openModule(hash);
  } else {
    renderOverview();
  }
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
echo "=== 6. Ensure compose override exists ==="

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
echo "=== 7. Update startup helper ==="

cat > up-cybersoc-worldclass-ui.sh <<'UP'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

if [ -x ./publish-worldclass-ui-data.sh ]; then
  ./publish-worldclass-ui-data.sh || true
fi

if [ -x ./publish-ui-operational-extensions.sh ]; then
  ./publish-ui-operational-extensions.sh || true
fi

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
echo "=== 8. Recreate frontend with upgraded UI ==="

$COMPOSE_UI up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 9. Install refresh cron ==="

(
  crontab -l 2>/dev/null | grep -v 'publish-ui-operational-extensions.sh'
  echo "*/5 * * * * cd /home/sajjad/cybersoc-platform && ./publish-ui-operational-extensions.sh >> /tmp/cybersoc-ui-ops.log 2>&1"
) | crontab -

echo
echo "=== 10. Create interactive UI verification script ==="

cat > verify-interactive-worldclass-ui.sh <<'VERIFY'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"
OUT="$OUT_DIR/interactive-worldclass-ui-latest.log"
SUMMARY="$OUT_DIR/interactive-worldclass-ui-latest-summary.txt"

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
echo "CyberSOC Interactive UI Verification"
echo "============================================================"

FAIL=0

echo
echo "=== 1. Route checks ==="
for url in \
  https://127.0.0.1/ \
  https://127.0.0.1/cybersoc-data/worldclass-ui.json \
  https://127.0.0.1/cybersoc-data/ui-ops.json \
  https://127.0.0.1/cybersoc-data/wazuh-status.json \
  https://127.0.0.1/cybersoc-data/reports-index.json \
  https://127.0.0.1/cybersoc-classic/
do
  CODE=$(curl -k -s -o /tmp/interactive-ui-route.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/interactive-ui-route.out 2>/dev/null || echo 0)
  echo "$url | HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    FAIL=$((FAIL + 1))
  fi
done

echo
echo "=== 2. Verify interactive labels and handlers in frontend ==="
for term in \
  "Alert Lifecycle" \
  "Asset Management" \
  "Settings and Configuration" \
  "openModule" \
  "openDrawer" \
  "openAction" \
  "renderKanban" \
  "renderAssets" \
  "renderSettings"
do
  if grep -q "$term" frontend-worldclass-ui/index.html; then
    echo "FOUND: $term"
  else
    echo "MISSING: $term"
    FAIL=$((FAIL + 1))
  fi
done

echo
echo "=== 3. Validate ui-ops JSON sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("frontend-worldclass-ui/data/ui-ops.json")
data = json.loads(p.read_text())
sections = {s.get("id"): s for s in data.get("sections", [])}
required = ["alert_lifecycle", "asset_management", "settings_configuration", "module_catalog"]
missing = [x for x in required if x not in sections]

print("generatedAt:", data.get("generatedAt"))
print("sections:", sorted(sections))
print("missing:", missing)

for sid in required:
    s = sections.get(sid)
    if not s:
        continue
    print(f"{sid}: scoreView={s.get('scoreView')} detailView={s.get('detailView')} rows={len(s.get('rows', []))}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 4. Verify operational views ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_ui_alert_lifecycle',
    'vw_ui_alert_lifecycle_summary',
    'vw_ui_asset_inventory'
  )
order by table_name;

select * from vw_ui_alert_lifecycle_summary limit 20;
select * from vw_ui_asset_inventory limit 20;
select * from soc_ui_settings_config order by category, setting_key;
select module_id, module_name, category, source_view, detail_view, operational_status
from soc_ui_module_catalog
order by category, module_name;
SQL

echo
echo "=== 5. Cron confirmation ==="
crontab -l | grep publish-ui-operational-extensions || true

echo
echo "=== 6. Final result ==="
if [ "$FAIL" -eq 0 ]; then
  echo "PASS: Interactive UI upgrade deployed. Alert lifecycle, asset management, settings, drawers, module navigation, and row clicks are present."
else
  echo "ATTENTION: $FAIL issue(s) found."
fi

{
  echo "CyberSOC Interactive UI Verification Summary"
  echo "Generated: $(date)"
  echo "Issue count: $FAIL"
  echo "Primary UI: https://10.50.35.186/"
  echo "Alert lifecycle: https://10.50.35.186/#alert_lifecycle"
  echo "Asset management: https://10.50.35.186/#asset_management"
  echo "Settings: https://10.50.35.186/#settings_configuration"
  echo "Full log: $OUT"
} > "$SUMMARY"

cat "$SUMMARY"

if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
VERIFY

chmod +x verify-interactive-worldclass-ui.sh

echo
echo "=== 11. Run verification ==="

./verify-interactive-worldclass-ui.sh

echo
echo "============================================================"
echo "INTERACTIVE UI UPGRADE DEPLOYED"
echo "============================================================"
echo "Main UI:"
echo "https://10.50.35.186/"
echo
echo "Direct workspaces:"
echo "https://10.50.35.186/#alert_lifecycle"
echo "https://10.50.35.186/#asset_management"
echo "https://10.50.35.186/#settings_configuration"
echo
echo "Verification:"
echo "./verify-interactive-worldclass-ui.sh"
echo
echo "Review:"
echo "cat reports/ui-wiring/interactive-ui-upgrade-latest-summary.txt"
echo "cat reports/ui-wiring/interactive-worldclass-ui-latest-summary.txt"
echo "============================================================"
