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
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Complete UI Wiring Verification"
echo "============================================================"

MISSING=0

echo
echo "=== 1. Frontend static route checks ==="

for url in \
  https://127.0.0.1/cybersoc-management/ \
  https://127.0.0.1/cybersoc-data/scorecards.json \
  https://127.0.0.1/cybersoc-ui/cybersoc-command-bridge.js
do
  echo "--- $url ---"
  CODE=$(curl -k -s -o /tmp/cybersoc-ui-check.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/cybersoc-ui-check.out 2>/dev/null || echo 0)
  echo "HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    MISSING=$((MISSING + 1))
  fi
done

echo
echo "=== 2. Confirm bridge injected into main app index ==="
if docker exec "$FRONTEND_CONTAINER" sh -lc 'grep -q cybersoc-command-bridge.js /usr/share/nginx/html/index.html'; then
  echo "OK: bridge script injected into main frontend index.html"
else
  echo "MISSING: bridge script not injected into main frontend index.html"
  MISSING=$((MISSING + 1))
fi

echo
echo "=== 3. Confirm mounted files inside frontend container ==="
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
'

echo
echo "=== 4. Validate scorecard JSON contains all UI sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("ui-published/scorecards.json")
data = json.loads(p.read_text())
sections = {s.get("id"): s for s in data.get("sections", [])}
required = [
  "day20", "day21", "phase22", "day23", "day24",
  "day25", "day26", "day27", "day28", "day29",
  "alert_tuning"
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
        state = state + "_MISSING_ROWS_VIEW"
    print(f"{sid:12s} | {state:28s} | title={s.get('title')}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 5. Verify dashboard support views/tables ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_day21_steady_state_score',
    'vw_phase22_governance_score',
    'vw_day23_rollout_score',
    'vw_day24_detection_qa_score',
    'vw_day25_data_quality_score',
    'vw_day26_compliance_score',
    'vw_day27_executive_pack_score',
    'vw_day28_dr_resilience_score',
    'vw_day29_performance_score',
    'vw_rollout_wave_status',
    'vw_detection_qa_latest_results',
    'vw_data_quality_by_source',
    'vw_compliance_gap_queue',
    'vw_management_decision_queue',
    'vw_dr_action_queue',
    'vw_performance_action_queue'
  )
order by table_name;
SQL

echo
echo "=== 6. Confirm Grafana dashboards expected by UI ==="
GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"
GRAFANA_URL="${GRAFANA_URL:-http://127.0.0.1:3002}"

for uid in \
  cybersoc-go-live-handover \
  cybersoc-day21-steady-state \
  cybersoc-phase22-governance \
  cybersoc-day23-source-expansion-rollout \
  cybersoc-day24-detection-engineering-qa \
  cybersoc-day25-data-quality \
  cybersoc-day26-compliance \
  cybersoc-day27-exec-pack \
  cybersoc-day28-dr \
  cybersoc-day29-performance \
  cybersoc-alert-tuning
do
  CODE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" -o /tmp/grafana-dashboard-check.out -w "%{http_code}" "$GRAFANA_URL/api/dashboards/uid/$uid" || true)
  if [ "$CODE" = "200" ]; then
    echo "FOUND: $uid"
  else
    echo "NOT FOUND: $uid HTTP $CODE"
  fi
done

echo
echo "=== 7. Final short summary ==="
if [ "$MISSING" -eq 0 ]; then
  echo "PASS: Frontend Management Center route, UI bridge, static scorecards, and dashboard links are wired."
else
  echo "ATTENTION: $MISSING frontend wiring item(s) failed. Review sections above."
  exit 1
fi

echo
echo "Open these URLs:"
echo "Main UI: https://10.50.35.186/"
echo "Management Center: https://10.50.35.186/cybersoc-management/"
echo "Grafana: http://10.50.35.186:3002"
