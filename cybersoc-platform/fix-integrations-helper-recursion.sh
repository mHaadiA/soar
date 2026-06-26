#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

FILE="src/components/Modules/Integrations.tsx"
TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/integrations-helper-recursion-fix-$TS"
mkdir -p "$BACKUP_DIR"

cp "$FILE" "$BACKUP_DIR/Integrations.tsx.bak"

echo "============================================================"
echo "Fix Integrations helper recursion / unused template"
echo "============================================================"

python3 - <<'PY'
from pathlib import Path
import re

p = Path("src/components/Modules/Integrations.tsx")
s = p.read_text()

# Ensure declaration is Partial<Record<...>>
s = re.sub(
    r"const\s+integrationTemplates\s*:\s*Record<Integration\['type'\],\s*IntegrationDraft>\s*=\s*\{",
    "const integrationTemplates: Partial<Record<Integration['type'], IntegrationDraft>> = {",
    s,
    count=1,
)

# Replace a broken helper if it exists.
helper_pattern = re.compile(
    r"const\s+getIntegrationTemplate\s*=\s*\(type:\s*Integration\['type'\]\):\s*IntegrationDraft\s*=>\s*\{[\s\S]*?\n\};",
    re.MULTILINE,
)

correct_helper = """const getIntegrationTemplate = (type: Integration['type']): IntegrationDraft => {
  return integrationTemplates[type] ?? {
    name: 'Custom Integration',
    type,
    vendor: 'custom',
    pollInterval: 'Manual',
    config: 'Configure this integration from Settings / Integrations.',
    allowedHosts: 'Restrict to approved source IPs and service accounts.',
  };
};"""

if helper_pattern.search(s):
    s = helper_pattern.sub(correct_helper, s, count=1)
else:
    marker = "const integrationTemplates: Partial<Record<Integration['type'], IntegrationDraft>> = {"
    idx = s.find(marker)
    if idx == -1:
        raise SystemExit("Could not find integrationTemplates declaration.")

    end = s.find("\n};", idx)
    if end == -1:
        raise SystemExit("Could not find end of integrationTemplates object.")

    insert_at = end + len("\n};")
    s = s[:insert_at] + "\n\n" + correct_helper + "\n" + s[insert_at:]

# Fix accidental recursive/helper corruption anywhere else.
s = s.replace("return getIntegrationTemplate(type) ?? {", "return integrationTemplates[type] ?? {")

# Make sure common external lookups use helper.
s = s.replace("integrationTemplates[selectedType]", "getIntegrationTemplate(selectedType)")
s = s.replace("integrationTemplates[integration.type]", "getIntegrationTemplate(integration.type)")

# IMPORTANT: undo replacement inside helper if the previous line changed it again.
s = s.replace("return getIntegrationTemplate(type) ?? {", "return integrationTemplates[type] ?? {")

p.write_text(s)

print("Patched Integrations.tsx")
PY

echo
echo "=== Show relevant code ==="
grep -n "integrationTemplates\|getIntegrationTemplate" "$FILE" | head -40

echo
echo "=== Build check ==="
npm run build

echo
echo "============================================================"
echo "Fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
