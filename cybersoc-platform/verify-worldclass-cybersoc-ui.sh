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
