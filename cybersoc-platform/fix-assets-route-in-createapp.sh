#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/assets-createapp-route-fix-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Fix /assets route in the actual createApp test route file"
echo "============================================================"

echo
echo "=== 1. Locate createApp and basic routes ==="
grep -RniE "createApp|dashboard/stats|honeypots|playbooks|app.get\('/assets'|app.get\\(\"/assets\"" backend/src \
  --exclude='*.test.js' \
  | head -200 || true

echo
echo "=== 2. Patch the route file actually used by basicRoutes.test.js ==="

python3 - <<'PY'
from pathlib import Path
import re

route_block = """
app.get('/assets', (req, res) => {
  res.json({
    success: true,
    assets: [
      {
        id: 'asset-001',
        name: 'CyberSOC Core Platform',
        type: 'platform',
        status: 'active',
        criticality: 'critical'
      }
    ]
  });
});

"""

candidates = []

for p in Path("backend/src").rglob("*.js"):
    if p.name.endswith(".test.js"):
        continue

    text = p.read_text(errors="ignore")

    score = 0
    if "createApp" in text:
        score += 20
    if "/dashboard/stats" in text:
        score += 30
    if "/honeypots" in text:
        score += 20
    if "/playbooks" in text:
        score += 20
    if "Route not found" in text:
        score += 10
    if "express()" in text:
        score += 10

    if score:
        candidates.append((score, p, text))

candidates.sort(key=lambda x: (-x[0], str(x[1])))

print("Candidates:")
for score, p, _ in candidates[:20]:
    print(f"{score:3d} {p}")

# Prefer the file that has the routes that are passing in the failing test.
target = None
for score, p, text in candidates:
    if "/dashboard/stats" in text and "/honeypots" in text and "/playbooks" in text:
        target = p
        break

if target is None:
    for score, p, text in candidates:
        if "createApp" in text and "Route not found" in text:
            target = p
            break

if target is None:
    raise SystemExit("ERROR: Could not identify route file used by basicRoutes.test.js")

text = target.read_text()
original = text

print(f"Selected target: {target}")

if "app.get('/assets'" in text or 'app.get("/assets"' in text:
    print("/assets already exists in selected target.")
else:
    # Insert before /threats routes or dashboard route, so it is clearly part of the basic route group.
    insert_markers = [
        "app.get('/threats'",
        'app.get("/threats"',
        "app.get('/dashboard/stats'",
        'app.get("/dashboard/stats"',
        "app.get('/honeypots'",
        'app.get("/honeypots"',
        "app.use(",
    ]

    inserted = False

    for marker in insert_markers:
        idx = text.find(marker)
        if idx != -1:
            text = text[:idx] + route_block + text[idx:]
            inserted = True
            break

    if not inserted:
        # Fallback: after app creation.
        m = re.search(r"const\s+app\s*=\s*express\(\)\s*;?", text)
        if not m:
            raise SystemExit(f"ERROR: Could not find insertion point in {target}")
        text = text[:m.end()] + "\n\n" + route_block + text[m.end():]

    backup = Path("backups") / f"{target.name}.before-assets-createapp-route"
    backup.parent.mkdir(exist_ok=True)
    backup.write_text(original)
    target.write_text(text)
    print("Inserted /assets route.")

print()
print("Relevant lines after patch:")
for i, line in enumerate(text.splitlines(), start=1):
    if "app.get('/assets'" in line or 'app.get("/assets"' in line or "/dashboard/stats" in line or "/honeypots" in line or "/playbooks" in line:
        print(f"{i}: {line}")
PY

echo
echo "=== 3. Run targeted test ==="
cd backend

BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/basicRoutes.test.js --runInBand

echo
echo "=== 4. Run full backend test suite ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

echo
echo "============================================================"
echo "Done. Backup folder: $BACKUP_DIR"
echo "============================================================"
