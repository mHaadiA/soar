#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="backend/src/routes/assets.js"
BACKUP_DIR="backups/assets-router-root-route-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Fix assets router root route for basicRoutes.test.js"
echo "============================================================"

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found"
  exit 1
fi

cp "$FILE" "$BACKUP_DIR/assets.js.bak"

echo
echo "=== Current assets route file ==="
sed -n '1,220p' "$FILE"

echo
echo "=== Patch assets router root GET / ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("backend/src/routes/assets.js")
s = p.read_text()
original = s

# Ensure dataStore import exists.
if "services/dataStore" not in s and "listRows" not in s:
    lines = s.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("const ") and "require(" in line:
            insert_at = i + 1
    lines.insert(insert_at, "const dataStore = require('../services/dataStore');")
    s = "\n".join(lines) + "\n"

# If dataStore not imported but destructuring style exists, normalize a safe import.
if "dataStore" not in s and "services/dataStore" not in s:
    lines = s.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("const ") and "require(" in line:
            insert_at = i + 1
    lines.insert(insert_at, "const dataStore = require('../services/dataStore');")
    s = "\n".join(lines) + "\n"

root_route = """
router.get('/', async (req, res) => {
  try {
    const result = await dataStore.listRows('assets');
    return res.json({
      success: true,
      assets: result.rows || [],
      source: result.source || 'unknown'
    });
  } catch (error) {
    return res.status(500).json({
      success: false,
      error: 'Failed to load assets',
      assets: []
    });
  }
});

"""

# Detect existing router.get('/') or router.get("")
has_root = bool(re.search(r"router\.get\(\s*['\"]\/['\"]", s))

if not has_root:
    # Insert after router declaration if possible.
    m = re.search(r"const\s+router\s*=\s*express\.Router\(\)\s*;?", s)
    if m:
        insert_at = m.end()
        s = s[:insert_at] + "\n" + root_route + s[insert_at:]
    else:
        # Fallback before module.exports
        idx = s.find("module.exports")
        if idx == -1:
            raise SystemExit("Could not find router declaration or module.exports in assets.js")
        s = s[:idx] + root_route + s[idx:]
    print("Inserted router.get('/') into assets.js")
else:
    print("assets.js already has router.get('/'); no root route inserted")

p.write_text(s)

print()
print("Relevant route lines:")
for i, line in enumerate(s.splitlines(), start=1):
    if "dataStore" in line or "router.get('/'" in line or "listRows('assets')" in line or "module.exports" in line:
        print(f"{i}: {line}")
PY

echo
echo "=== Validate syntax ==="
node -c "$FILE"

echo
echo "=== Run targeted basicRoutes test ==="
cd backend
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/basicRoutes.test.js --runInBand

echo
echo "=== Run full backend tests ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

echo
echo "============================================================"
echo "assets router root route fixed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
