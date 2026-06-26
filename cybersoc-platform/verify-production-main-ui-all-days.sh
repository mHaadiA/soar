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
