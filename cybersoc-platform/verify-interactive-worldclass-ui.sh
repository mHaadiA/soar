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
