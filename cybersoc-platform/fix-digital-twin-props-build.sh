#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="src/components/Modules/soc/DigitalTwin.tsx"
BACKUP_DIR="backups/digital-twin-props-fix-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Fix DigitalTwin TypeScript props compatibility"
echo "============================================================"

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found"
  exit 1
fi

cp "$FILE" "$BACKUP_DIR/DigitalTwin.tsx.bak"

python3 - <<'PY'
from pathlib import Path
import re

p = Path("src/components/Modules/soc/DigitalTwin.tsx")
s = p.read_text()
original = s

# Add a permissive prop type so DigitalTwin can be rendered by the common SOC shell.
if "type DigitalTwinProps" not in s:
    marker = "type DigitalTwinResponse = {"
    insert = """type DigitalTwinProps = {
  activeModule?: unknown;
  onNavigate?: unknown;
  onOpenDrawer?: unknown;
  onSignOut?: unknown;
  [key: string]: unknown;
};

"""
    if marker in s:
        s = s.replace(marker, insert + marker, 1)
    else:
        s = insert + s

# Replace no-props function signature with props-compatible signature.
s = s.replace(
    "export default function DigitalTwin() {",
    "export default function DigitalTwin(_props: DigitalTwinProps = {}) {"
)

# In case spacing differs.
s = re.sub(
    r"export\s+default\s+function\s+DigitalTwin\s*\(\s*\)\s*\{",
    "export default function DigitalTwin(_props: DigitalTwinProps = {}) {",
    s,
    count=1
)

p.write_text(s)

if s != original:
    print("Patched DigitalTwin props.")
else:
    print("No change needed.")
PY

echo
echo "=== Confirm DigitalTwin signature ==="
grep -n "DigitalTwinProps\|function DigitalTwin" "$FILE" | head -20

echo
echo "=== Build frontend ==="
npm run build

echo
echo "============================================================"
echo "DigitalTwin props fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
