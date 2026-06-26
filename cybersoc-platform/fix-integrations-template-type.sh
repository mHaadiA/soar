#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="src/components/Modules/Integrations.tsx"
BACKUP_DIR="backups/integrations-type-fix-$TS"
mkdir -p "$BACKUP_DIR"

cp "$FILE" "$BACKUP_DIR/Integrations.tsx.bak"

python3 - <<'PY'
from pathlib import Path
import re

p = Path("src/components/Modules/Integrations.tsx")
s = p.read_text()

old = "const integrationTemplates: Record<Integration['type'], IntegrationDraft> = {"
new = "const integrationTemplates: Partial<Record<Integration['type'], IntegrationDraft>> = {"

if old in s:
    s = s.replace(old, new)
else:
    s = re.sub(
        r"const\s+integrationTemplates\s*:\s*Record<Integration\['type'\],\s*IntegrationDraft>\s*=\s*\{",
        new,
        s,
        count=1,
    )

p.write_text(s)
print("Patched integrationTemplates as Partial<Record<Integration['type'], IntegrationDraft>>")
PY

echo
echo "=== Build check ==="
npm run build

echo
echo "============================================================"
echo "Integrations template type fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
