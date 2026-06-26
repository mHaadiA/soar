#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "Fix Grafana Dashboard UID Length"
echo "============================================================"

echo
echo "=== 1. Patch long dashboard UIDs ==="

python3 - <<'PY'
import json
from pathlib import Path

uid_map = {
    "grafana-dashboards/alert-tuning-operational-acceptance-dashboard.json": "cybersoc-alert-tuning",
    "grafana-dashboards/day21-steady-state-soc-operations-dashboard.json": "cybersoc-day21-steady-state",
    "grafana-dashboards/day25-data-quality-parser-hardening-dashboard.json": "cybersoc-day25-data-quality",
}

for file_path, new_uid in uid_map.items():
    p = Path(file_path)
    if not p.exists():
        print(f"MISSING: {file_path}")
        continue

    data = json.loads(p.read_text())
    old_uid = data.get("uid")
    data["uid"] = new_uid

    backup = p.with_suffix(p.suffix + ".uidfix.bak")
    if not backup.exists():
        backup.write_text(p.read_text())

    p.write_text(json.dumps(data, indent=2) + "\n")

    print(f"PATCHED: {p.name}")
    print(f"  old uid: {old_uid} len={len(old_uid or '')}")
    print(f"  new uid: {new_uid} len={len(new_uid)}")
PY

echo
echo "=== 2. Validate all dashboard JSON and UID lengths ==="

python3 - <<'PY'
import json
from pathlib import Path

bad = False

for p in sorted(Path("grafana-dashboards").glob("*.json")):
    try:
        data = json.loads(p.read_text())
        uid = data.get("uid", "")
        title = data.get("title", "")
        panels = len(data.get("panels", []))

        if len(uid) > 40:
            print(f"BAD UID LENGTH | {p.name} | uid={uid} | len={len(uid)}")
            bad = True
        else:
            print(f"OK | {p.name} | uid={uid} | len={len(uid)} | title={title} | panels={panels}")

    except Exception as e:
        print(f"BAD JSON | {p.name} | {e}")
        bad = True

if bad:
    raise SystemExit(1)
PY

echo
echo "=== 3. Restart Grafana ==="

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  restart grafana

echo "Waiting for Grafana provisioning..."
sleep 20

echo
echo "=== 4. Check Grafana logs for provisioning errors ==="

docker logs --tail=300 cybersoc-platform-grafana-1 | \
  grep -Ei 'alert-tuning|steady-state|data-quality|uid too long|dashboard|provision|error|failed|invalid' || true

echo
echo "=== 5. Verify dashboards through Grafana API ==="

GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"

for uid in \
  cybersoc-alert-tuning \
  cybersoc-day21-steady-state \
  cybersoc-day25-data-quality
do
  echo
  echo "--- UID: $uid ---"
  curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" \
    "http://127.0.0.1:3002/api/dashboards/uid/$uid" | \
    python3 -c '
import json, sys
raw = sys.stdin.read()
try:
    data = json.loads(raw)
    if "dashboard" in data:
        d = data["dashboard"]
        print("FOUND | uid=%s | title=%s" % (d.get("uid"), d.get("title")))
    else:
        print(raw)
except Exception:
    print(raw)
'
done

echo
echo "============================================================"
echo "UID fix completed."
echo "============================================================"
