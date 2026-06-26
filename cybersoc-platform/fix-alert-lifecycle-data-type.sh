#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="src/components/Modules/soc/AlertLifecycle.tsx"
BACKUP="backups/ts-build-fix-$TS"
mkdir -p "$BACKUP"

cp "$FILE" "$BACKUP/AlertLifecycle.tsx.bak"

python3 - <<'PY'
from pathlib import Path
import re

p = Path("src/components/Modules/soc/AlertLifecycle.tsx")
s = p.read_text()

old = """const alerts = (Array.isArray(response.data?.alerts) ? response.data.alerts : []) as AlertRow[];"""

new = """const payload = (
        response.data &&
        typeof response.data === 'object' &&
        !Array.isArray(response.data)
          ? response.data
          : {}
      ) as { alerts?: AlertRow[] };

      const alerts = Array.isArray(payload.alerts) ? payload.alerts : [];"""

if old in s:
    s = s.replace(old, new)
else:
    s = re.sub(
        r"const\s+alerts\s*=\s*\(Array\.isArray\(response\.data\?\.alerts\)\s*\?\s*response\.data\.alerts\s*:\s*\[\]\)\s*as\s*AlertRow\[\];",
        new,
        s
    )

p.write_text(s)
print("Patched AlertLifecycle.tsx response.data typing")
PY

echo
echo "=== Build check ==="
npm run build

echo
echo "============================================================"
echo "AlertLifecycle TypeScript patch completed."
echo "Backup saved in: $BACKUP"
echo "============================================================"
