#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/account-security-settings-control-plane-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/account-security-settings-control-plane-$TS.log"
LATEST="$OUT_DIR/account-security-settings-control-plane-latest.log"

exec > >(tee -a "$LOG") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

TARGET="src/components/Modules/soc/SettingsControlPlane.tsx"
CARD="src/components/Modules/soc/ChangePasswordCard.tsx"

echo "============================================================"
echo "Mount Account Security into active Settings Control Plane"
echo "============================================================"

if [ ! -f "$TARGET" ]; then
  echo "ERROR: Active Settings Control Plane not found: $TARGET"
  exit 1
fi

if [ ! -f "$CARD" ]; then
  echo "ERROR: ChangePasswordCard not found: $CARD"
  exit 1
fi

cp "$TARGET" "$BACKUP_DIR/SettingsControlPlane.tsx.bak"

python3 - <<'PY'
from pathlib import Path
import re

target = Path("src/components/Modules/soc/SettingsControlPlane.tsx")
text = target.read_text()
original = text

# Same directory import.
if "ChangePasswordCard" not in text:
    lines = text.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("import "):
            insert_at = i + 1
    lines.insert(insert_at, "import ChangePasswordCard from './ChangePasswordCard';")
    text = "\n".join(lines)

# Add a visible section in the active Settings Control Plane.
if "<ChangePasswordCard" not in text:
    block = """
      <div className="mt-6">
        <ChangePasswordCard />
      </div>
"""

    # Best placement: after WorkspaceHeader if present.
    m = re.search(r"(<WorkspaceHeader[\\s\\S]*?/>)", text)
    if m:
        text = text[:m.end()] + block + text[m.end():]
    else:
        # Otherwise insert right after first returned wrapper.
        patterns = [
            r"(return\\s*\\(\\s*<main[^>]*>)",
            r"(return\\s*\\(\\s*<section[^>]*>)",
            r"(return\\s*\\(\\s*<div[^>]*>)",
            r"(return\\s*\\(\\s*<>\\s*)",
        ]

        inserted = False
        for pat in patterns:
            if re.search(pat, text):
                text = re.sub(pat, r"\\1" + block, text, count=1)
                inserted = True
                break

        if not inserted:
            raise SystemExit("Could not safely inject <ChangePasswordCard /> into SettingsControlPlane.tsx")

if text != original:
    target.write_text(text)
    print("Updated SettingsControlPlane.tsx")
else:
    print("SettingsControlPlane.tsx already contains ChangePasswordCard")
PY

echo
echo "=== Source confirmation ==="
grep -Rni "Account Security\|ChangePasswordCard\|Change Password" \
  src/components/Modules/soc/SettingsControlPlane.tsx \
  src/components/Modules/soc/ChangePasswordCard.tsx \
  | head -80 || true

echo
echo "=== Build frontend ==="
npm run build

echo
echo "=== Rebuild and recreate frontend/backend ==="
$COMPOSE up -d --build backend frontend

echo "Waiting for services..."
sleep 15

echo
echo "=== Verify running frontend bundle contains Account Security ==="
docker exec cybersoc-platform-frontend-1 sh -lc '
grep -Rni "Account Security\|Change Password" /usr/share/nginx/html 2>/dev/null | head -50 || true
'

echo
echo "=== Verify password endpoint ==="
curl -k -s -o /tmp/change-password-check.out \
  -w "POST /api/account/change-password HTTP %{http_code}\n" \
  -H "Content-Type: application/json" \
  -d "{}" \
  https://127.0.0.1/api/account/change-password || true

echo "--- body ---"
cat /tmp/change-password-check.out || true
echo

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo "Open Settings and hard refresh with Ctrl+F5."
echo "Expected endpoint result: HTTP 400 with 'Email is required.'"
echo "Review log: $LATEST"
echo "============================================================"
