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
