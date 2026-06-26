#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"
GRAFANA_URL="${GRAFANA_URL:-http://127.0.0.1:3002}"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Dashboard and UI Reflection Verification"
echo "============================================================"

echo
echo "=== 1. Container and service status ==="
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -E 'frontend|backend|api-shim|grafana|postgres|redis|wazuh' || true

echo
echo "=== 2. UI/API health checks ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/ui-api-check.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
  head -c 200 /tmp/ui-api-check.out || true
  echo
done

echo
echo "=== 3. Validate dashboard JSON files and UID length ==="
python3 - <<'PY'
import json
from pathlib import Path

required = {
  "day20-go-live-handover-dashboard.json": "CyberSOC Day 20 Go-Live Handover and SOC Operations",
  "day21-steady-state-soc-operations-dashboard.json": "CyberSOC Day 21 Steady-State SOC Operations",
  "phase22-soc-governance-dashboard.json": "CyberSOC Phase 22 Governance, Audit Evidence, and Signoffs",
  "day23-source-expansion-rollout-dashboard.json": "CyberSOC Day 23 Source Expansion and Endpoint Rollout",
  "day24-detection-engineering-qa-dashboard.json": "CyberSOC Day 24 Detection Engineering QA and MITRE Coverage",
  "day25-data-quality-parser-hardening-dashboard.json": "CyberSOC Day 25 Data Quality and Parser Hardening",
  "day26-compliance-evidence-dashboard.json": "CyberSOC Day 26 Compliance Evidence and Regulator Reporting",
  "day27-executive-management-pack-dashboard.json": "CyberSOC Day 27 Executive Management Pack and SLA Scorecards",
  "day28-dr-resilience-dashboard.json": "CyberSOC Day 28 Backup Restore Drill and DR Resilience",
  "day29-performance-capacity-dashboard.json": "CyberSOC Day 29 Performance, Retention, and Capacity",
  "alert-tuning-operational-acceptance-dashboard.json": "CyberSOC Alert Tuning and Operational Acceptance"
}

base = Path("grafana-dashboards")
bad = False

for fname, expected_title in required.items():
    p = base / fname
    if not p.exists():
        print(f"MISSING FILE | {fname}")
        bad = True
        continue

    try:
        data = json.loads(p.read_text())
    except Exception as e:
        print(f"BAD JSON | {fname} | {e}")
        bad = True
        continue

    uid = data.get("uid", "")
    title = data.get("title", "")
    panels = len(data.get("panels", []))

    status = "OK"
    issues = []

    if len(uid) > 40:
        status = "BAD"
        issues.append(f"uid too long len={len(uid)}")

    if title != expected_title:
        status = "WARN"
        issues.append(f"title mismatch: {title}")

    if panels == 0:
        status = "WARN"
        issues.append("no panels")

    print(f"{status} | {fname} | uid={uid} | len={len(uid)} | panels={panels} | title={title}")
    if issues:
        print("  " + "; ".join(issues))

if bad:
    raise SystemExit(1)
PY

echo
echo "=== 4. Confirm dashboards mounted inside Grafana container ==="
docker exec cybersoc-platform-grafana-1 sh -lc '
for f in \
  day20-go-live-handover-dashboard.json \
  day21-steady-state-soc-operations-dashboard.json \
  phase22-soc-governance-dashboard.json \
  day23-source-expansion-rollout-dashboard.json \
  day24-detection-engineering-qa-dashboard.json \
  day25-data-quality-parser-hardening-dashboard.json \
  day26-compliance-evidence-dashboard.json \
  day27-executive-management-pack-dashboard.json \
  day28-dr-resilience-dashboard.json \
  day29-performance-capacity-dashboard.json \
  alert-tuning-operational-acceptance-dashboard.json
do
  if [ -f "/var/lib/grafana/dashboards/$f" ]; then
    echo "MOUNTED: $f"
  else
    echo "NOT MOUNTED: $f"
  fi
done
'

echo
echo "=== 5. Grafana provisioning logs - recent errors/warnings ==="
docker logs --tail=400 cybersoc-platform-grafana-1 | grep -Ei 'uid too long|dashboard|provision|error|failed|invalid|skipping' || true

echo
echo "=== 6. Grafana API dashboard search ==="
for q in \
  "Day 20" \
  "Day 21" \
  "Phase 22" \
  "Day 23" \
  "Day 24" \
  "Day 25" \
  "Day 26" \
  "Day 27" \
  "Day 28" \
  "Day 29" \
  "Alert Tuning"
do
  echo
  echo "--- Search: $q ---"
  curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" \
    "$GRAFANA_URL/api/search?query=$(printf '%s' "$q" | sed 's/ /%20/g')" | python3 -m json.tool 2>/dev/null || true
done

echo
echo "=== 7. Exact dashboard UID verification ==="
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
  echo
  echo "--- UID: $uid ---"
  curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" \
    "$GRAFANA_URL/api/dashboards/uid/$uid" | python3 - <<'PY'
import json, sys
raw = sys.stdin.read()
try:
    data = json.loads(raw)
    if "dashboard" in data:
        d = data["dashboard"]
        print(f"FOUND | uid={d.get('uid')} | title={d.get('title')} | panels={len(d.get('panels', []))}")
    else:
        print(raw)
except Exception:
    print(raw)
PY
done

echo
echo "=== 8. Verify dashboard database views exist ==="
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
    'vw_capacity_forecast_latest',
    'vw_api_latency_latest',
    'vw_performance_action_queue',
    'vw_dr_action_queue',
    'vw_management_decision_queue',
    'vw_compliance_gap_queue',
    'vw_rollout_wave_status',
    'vw_detection_qa_latest_results',
    'vw_data_quality_by_source'
  )
order by table_name;
SQL

echo
echo "=== 9. Verify scorecard data used by dashboards ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select 'Day21 steady state' as dashboard, row_to_json(x) as data
from (select * from vw_day21_steady_state_score) x;

select 'Phase22 governance' as dashboard, row_to_json(x) as data
from (select * from vw_phase22_governance_score) x;

select 'Day23 rollout' as dashboard, row_to_json(x) as data
from (select * from vw_day23_rollout_score) x;

select 'Day24 detection QA' as dashboard, row_to_json(x) as data
from (select * from vw_day24_detection_qa_score) x;

select 'Day25 data quality' as dashboard, row_to_json(x) as data
from (select * from vw_day25_data_quality_score) x;

select 'Day26 compliance' as dashboard, row_to_json(x) as data
from (select * from vw_day26_compliance_score) x;

select 'Day27 executive pack' as dashboard, row_to_json(x) as data
from (select * from vw_day27_executive_pack_score) x;

select 'Day28 DR resilience' as dashboard, row_to_json(x) as data
from (select * from vw_day28_dr_resilience_score) x;

select 'Day29 performance' as dashboard, row_to_json(x) as data
from (select * from vw_day29_performance_score) x;
SQL

echo
echo "=== 10. Dashboard JSON files that still have UID > 40 ==="
python3 - <<'PY'
import json
from pathlib import Path

found = False
for p in sorted(Path("grafana-dashboards").glob("*.json")):
    try:
        d = json.loads(p.read_text())
        uid = d.get("uid", "")
        if len(uid) > 40:
            found = True
            print(f"{p.name} uid={uid} len={len(uid)}")
    except Exception as e:
        found = True
        print(f"{p.name} JSON error: {e}")

if not found:
    print("OK: No dashboard UID exceeds 40 characters.")
PY

echo
echo "============================================================"
echo "FINAL SHORT SUMMARY"
echo "============================================================"

echo
echo "Manual UI confirmation:"
echo "Open Grafana → Dashboards → CyberSOC Command Center"
echo
echo "Expected dashboards now visible:"
echo "- CyberSOC Day 20 Go-Live Handover and SOC Operations"
echo "- CyberSOC Day 21 Steady-State SOC Operations"
echo "- CyberSOC Phase 22 Governance, Audit Evidence, and Signoffs"
echo "- CyberSOC Day 23 Source Expansion and Endpoint Rollout"
echo "- CyberSOC Day 24 Detection Engineering QA and MITRE Coverage"
echo "- CyberSOC Day 25 Data Quality and Parser Hardening"
echo "- CyberSOC Day 26 Compliance Evidence and Regulator Reporting"
echo "- CyberSOC Day 27 Executive Management Pack and SLA Scorecards"
echo "- CyberSOC Day 28 Backup Restore Drill and DR Resilience"
echo "- CyberSOC Day 29 Performance, Retention, and Capacity"
echo "- CyberSOC Alert Tuning and Operational Acceptance"

echo
echo "If any dashboard is missing from Grafana search but file is mounted, restart Grafana:"
echo "docker compose -f docker-compose.production.yml -f docker-compose.fix.yml -f docker-compose.grafana.yml -f docker-compose.frontend.yml -f docker-compose.performance.yml -f docker-compose.api-shim.yml -f docker-compose.api-shim-network.yml restart grafana"

echo
echo "Verification completed."
