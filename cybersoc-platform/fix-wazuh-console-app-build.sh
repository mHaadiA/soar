#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/fix-wazuh-console-app-build-$TS"
mkdir -p "$BACKUP_DIR"

APP="src/App.tsx"

echo "============================================================"
echo "Fix Wazuh Console frontend build issue"
echo "============================================================"

if [ ! -f "$APP" ]; then
  echo "ERROR: $APP not found"
  exit 1
fi

cp "$APP" "$BACKUP_DIR/App.tsx.bak"

echo
echo "=== 1. Remove invalid WazuhConsole cases from App.tsx ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("src/App.tsx")
s = p.read_text()
original = s

# Remove WazuhConsole import added by the previous script.
s = re.sub(
    r"^\s*import\s+WazuhConsole\s+from\s+['\"]\.\/components\/Modules\/soc\/WazuhConsole['\"];\s*\n",
    "",
    s,
    flags=re.MULTILINE,
)

# Remove the injected invalid switch-case block.
s = re.sub(
    r"\n\s*case ['\"]wazuh-console['\"]:\s*"
    r"\n\s*case ['\"]wazuh_dashboard['\"]:\s*"
    r"\n\s*case ['\"]wazuh-dashboard['\"]:\s*"
    r"\n\s*case ['\"]wazuh-analyst-console['\"]:\s*"
    r"\n\s*return\s+<WazuhConsole\s*\/>;\s*",
    "\n",
    s,
    flags=re.MULTILINE,
)

# Remove any remaining one-off WazuhConsole case block if spacing differed.
s = re.sub(
    r"\n\s*case ['\"]wazuh-[^'\"]+['\"]:[\s\S]{0,300}?return\s+<WazuhConsole\s*\/>;\s*",
    "\n",
    s,
    count=1,
)

p.write_text(s)

if s != original:
    print("Patched App.tsx")
else:
    print("No App.tsx WazuhConsole block found, no change made.")
PY

echo
echo "=== 2. Check remaining WazuhConsole references ==="
grep -Rni "WazuhConsole\|wazuh-console\|wazuh-dashboard\|wazuh-analyst-console" src public backend/src | head -120 || true

echo
echo "=== 3. Build frontend ==="
npm run build

echo
echo "=== 4. Run backend tests ==="
cd backend
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

cd /home/sajjad/cybersoc-platform

echo
echo "=== 5. Rebuild backend/frontend ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  up -d --build backend frontend

sleep 20

echo
echo "=== 6. Verify Wazuh Console routes ==="

curl -k -s -o /tmp/wazuh-console-page.out \
  -w "GET /wazuh-console/ HTTP %{http_code}\n" \
  https://127.0.0.1/wazuh-console/ || true

head -c 500 /tmp/wazuh-console-page.out || true
echo

curl -k -s -o /tmp/wazuh-console-api.out \
  -w "GET /api/soc/wazuh-console HTTP %{http_code}\n" \
  https://127.0.0.1/api/soc/wazuh-console || true

head -c 1000 /tmp/wazuh-console-api.out || true
echo

echo
echo "=== 7. Check Wazuh Dashboard direct reachability ==="
curl -k -s -o /tmp/wazuh-dashboard.out \
  -w "Wazuh Dashboard :5601 HTTP %{http_code}\n" \
  https://127.0.0.1:5601/ || true

head -c 500 /tmp/wazuh-dashboard.out || true
echo

echo
echo "============================================================"
echo "Fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo
echo "Open:"
echo "https://10.50.35.186/wazuh-console/"
echo
echo "If :5601 is unreachable, Wazuh Manager/Indexer are running but Wazuh Dashboard is not running/exposed yet."
echo "============================================================"
