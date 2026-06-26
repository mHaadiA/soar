#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="backend/src/server.js"
BACKUP_DIR="backups/remove-broken-auto-register-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Remove broken auto-register integration SQL from server.js"
echo "============================================================"

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found"
  exit 1
fi

cp "$FILE" "$BACKUP_DIR/server.js.bak"

echo
echo "=== 1. Show current broken area ==="
nl -ba "$FILE" | sed -n '210,235p' || true

echo
echo "=== 2. Remove auto-register block safely ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("backend/src/server.js")
s = p.read_text()
original = s

# Remove the broken Auto-register integrations block that was injected into server startup.
# It starts with the comment and continues through raw(...).catch(console.error); lines.
s = re.sub(
    r"\n\s*//\s*Auto-register integrations\s*\n"
    r"(?:\s*require\([^\n]*database[^\n]*\)\.raw\([\s\S]*?\)\.catch\(console\.error\);\s*\n)+",
    "\n",
    s,
    flags=re.MULTILINE,
)

# Also remove any single leftover lines that reference the bad path or INSERT.
lines = []
for line in s.splitlines():
    if 'require("./backend/src/config/database")' in line:
        continue
    if "INSERT INTO integrations" in line and "int-wazuh" in line:
        continue
    if "Integrations count:" in line:
        continue
    lines.append(line)

s = "\n".join(lines) + "\n"

if s == original:
    print("No matching broken auto-register block found. Checking for problematic patterns...")
else:
    p.write_text(s)
    print("Removed broken auto-register block from server.js.")

PY

echo
echo "=== 3. Confirm no broken patterns remain ==="
grep -n "Auto-register integrations\|backend/src/config/database\|INSERT INTO integrations\|Integrations count" "$FILE" || true

echo
echo "=== 4. Syntax check ==="
node -c "$FILE"

echo
echo "=== 5. Run targeted tests ==="
cd backend

BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/soc.test.js src/server.test.js --runInBand

echo
echo "=== 6. Run full backend tests ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

echo
echo "============================================================"
echo "server.js auto-register cleanup completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
