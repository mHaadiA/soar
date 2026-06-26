#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/ts-build-fix-$TS"
mkdir -p "$BACKUP_DIR"

FILES=(
  "src/components/Modules/soc/IntegrationsHealth.tsx"
  "src/components/Modules/soc/InvestigationWorkspace.tsx"
  "src/components/Modules/soc/MissionControl.tsx"
)

echo "============================================================"
echo "Fix CyberSOC UI TypeScript build errors"
echo "============================================================"

for f in "${FILES[@]}"; do
  if [ -f "$f" ]; then
    cp "$f" "$BACKUP_DIR/$(basename "$f").bak"
    echo "Backed up: $f"
  else
    echo "MISSING: $f"
  fi
done

python3 - <<'PY'
from pathlib import Path
import re

# ------------------------------------------------------------
# 1. Fix IntegrationsHealth.tsx
#    - node.detail exists only on some node shapes
#    - ShellAction.context expects JsonObject-compatible value
# ------------------------------------------------------------

p = Path("src/components/Modules/soc/IntegrationsHealth.tsx")
if p.exists():
    s = p.read_text()

    s = s.replace(
        "detail: node.detail,",
        "detail: 'detail' in node ? node.detail : undefined,"
    )

    s = s.replace(
        "detail: node.detail }",
        "detail: 'detail' in node ? node.detail : undefined }"
    )

    s = s.replace(
        "detail: node.detail, }",
        "detail: 'detail' in node ? node.detail : undefined, }"
    )

    s = s.replace(
        "detail: node.detail",
        "detail: 'detail' in node ? node.detail : undefined"
    )

    # Fix context assignment where context is Record<string, unknown>
    # and ShellAction expects JsonObject.
    s = re.sub(
        r"(\n\s*)context,",
        r"\1context: context as any,",
        s,
        count=1
    )

    p.write_text(s)
    print("Patched IntegrationsHealth.tsx")


# ------------------------------------------------------------
# 2. Fix InvestigationWorkspace.tsx
#    Object.entries can produce unknown labels under strict typing.
# ------------------------------------------------------------

p = Path("src/components/Modules/soc/InvestigationWorkspace.tsx")
if p.exists():
    s = p.read_text()

    s = s.replace("key={label}", "key={String(label)}")
    s = s.replace(">{label}</div>", ">{String(label)}</div>")

    p.write_text(s)
    print("Patched InvestigationWorkspace.tsx")


# ------------------------------------------------------------
# 3. Fix MissionControl.tsx unused import
# ------------------------------------------------------------

p = Path("src/components/Modules/soc/MissionControl.tsx")
if p.exists():
    s = p.read_text()

    s = s.replace(
        "import { AlertTriangle, CheckCircle2, Database, ExternalLink, Radar, ShieldAlert, Wrench } from 'lucide-react';",
        "import { CheckCircle2, Database, ExternalLink, Radar, ShieldAlert, Wrench } from 'lucide-react';"
    )

    s = s.replace(
        "import { AlertTriangle, ",
        "import { "
    )

    p.write_text(s)
    print("Patched MissionControl.tsx")
PY

echo
echo "=== TypeScript build check ==="
npm run build

echo
echo "============================================================"
echo "TypeScript build fix completed."
echo "Backups saved in: $BACKUP_DIR"
echo "============================================================"
