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
