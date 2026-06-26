#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "Grafana Dashboard Provisioning Check"
echo "============================================================"

echo
echo "=== 1. Validate JSON files on host ==="
python3 - <<'PY'
import json
from pathlib import Path

for p in sorted(Path("grafana-dashboards").glob("*.json")):
    try:
        data = json.loads(p.read_text())
        print(f"OK | {p.name} | uid={data.get('uid')} | title={data.get('title')} | panels={len(data.get('panels', []))}")
    except Exception as e:
        print(f"BAD | {p.name} | {e}")
PY

echo
echo "=== 2. Check the three dashboards we expected ==="
python3 - <<'PY'
import json
from pathlib import Path

files = [
  "grafana-dashboards/alert-tuning-operational-acceptance-dashboard.json",
  "grafana-dashboards/day21-steady-state-soc-operations-dashboard.json",
  "grafana-dashboards/day25-data-quality-parser-hardening-dashboard.json",
]

for f in files:
    p = Path(f)
    if not p.exists():
        print(f"MISSING FILE: {f}")
        continue

    data = json.loads(p.read_text())
    print()
    print(f"FILE: {f}")
    print(f"UID: {data.get('uid')}")
    print(f"TITLE: {data.get('title')}")
    print(f"SCHEMA: {data.get('schemaVersion')}")
    print(f"PANELS: {len(data.get('panels', []))}")
PY

echo
echo "=== 3. Grafana provisioning logs ==="
docker logs --tail=300 cybersoc-platform-grafana-1 | grep -Ei 'dashboard|provision|error|failed|invalid|json|uid|title' || true

echo
echo "=== 4. Dashboards loaded inside Grafana DB/search API ==="
GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"

for q in \
  "Alert Tuning" \
  "Steady-State" \
  "Data Quality" \
  "Day 21" \
  "Day 25"
do
  echo
  echo "--- Search: $q ---"
  curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" \
    "http://127.0.0.1:3002/api/search?query=$(printf '%s' "$q" | sed 's/ /%20/g')" || true
  echo
done

echo
echo "=== 5. Exact UID checks ==="
for uid in \
  cybersoc-alert-tuning-operational-acceptance \
  cybersoc-day21-steady-state-soc-operations \
  cybersoc-day25-data-quality-parser-hardening
do
  echo
  echo "--- UID: $uid ---"
  curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" \
    "http://127.0.0.1:3002/api/dashboards/uid/$uid" | head -c 500 || true
  echo
done

echo
echo "============================================================"
echo "Check completed."
echo "============================================================"
