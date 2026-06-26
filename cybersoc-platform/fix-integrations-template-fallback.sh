#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

FILE="src/components/Modules/Integrations.tsx"
TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/integrations-fallback-fix-$TS"
mkdir -p "$BACKUP_DIR"
cp "$FILE" "$BACKUP_DIR/Integrations.tsx.bak"

python3 - <<'PY'
from pathlib import Path

p = Path("src/components/Modules/Integrations.tsx")
s = p.read_text()

marker = "const integrationTemplates: Partial<Record<Integration['type'], IntegrationDraft>> = {"

if marker not in s:
    raise SystemExit("Could not find patched integrationTemplates declaration.")

helper = """
const getIntegrationTemplate = (type: Integration['type']): IntegrationDraft => {
  return integrationTemplates[type] ?? {
    name: 'Custom Integration',
    type,
    vendor: 'custom',
    pollInterval: 'Manual',
    config: 'Configure this integration from Settings / Integrations.',
    allowedHosts: 'Restrict to approved source IPs and service accounts.',
  };
};

"""

if "const getIntegrationTemplate =" not in s:
    # Insert helper after the integrationTemplates object.
    idx = s.find(marker)
    end = s.find("\n};", idx)
    if end == -1:
        raise SystemExit("Could not find end of integrationTemplates object.")
    insert_at = end + len("\n};")
    s = s[:insert_at] + "\n\n" + helper + s[insert_at:]

# Replace common direct template lookup patterns.
s = s.replace("integrationTemplates[selectedType]", "getIntegrationTemplate(selectedType)")
s = s.replace("integrationTemplates[type]", "getIntegrationTemplate(type)")
s = s.replace("integrationTemplates[integration.type]", "getIntegrationTemplate(integration.type)")

p.write_text(s)
print("Added getIntegrationTemplate fallback.")
PY

npm run build

echo
echo "Fallback fix completed. Backup saved in: $BACKUP_DIR"
