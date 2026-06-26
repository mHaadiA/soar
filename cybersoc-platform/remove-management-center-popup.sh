#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"
LOG="$OUT_DIR/remove-management-center-popup-$TS.log"
LATEST="$OUT_DIR/remove-management-center-popup-latest.log"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Remove CyberSOC Management Center floating popup"
echo "============================================================"

echo
echo "=== 1. Search for old Management Center bridge artifacts ==="

grep -Rni \
  "cybersoc-command-bridge\|cybersoc-management-fab\|cybersoc-management-strip\|Management Center\|Governance and Readiness" \
  . \
  --exclude-dir=node_modules \
  --exclude-dir=.git \
  --exclude-dir=dist \
  --exclude-dir=build \
  --exclude-dir=backups \
  --exclude-dir=reports \
  | head -100 || true

echo
echo "=== 2. Remove old bridge injection from source/static files if present ==="

python3 - <<'PY'
from pathlib import Path
import re

targets = []
for pattern in [
    "index.html",
    "src/**/*.tsx",
    "src/**/*.ts",
    "src/**/*.jsx",
    "src/**/*.js",
    "public/**/*.html",
    "public/**/*.js",
]:
    targets.extend(Path(".").glob(pattern))

changed = []

for p in targets:
    if not p.is_file():
        continue

    text = p.read_text(errors="ignore")
    original = text

    # Remove old injected bridge script.
    text = re.sub(
        r'<script\s+src=["\']/cybersoc-ui/cybersoc-command-bridge\.js[^"\']*["\']\s*>\s*</script>',
        '',
        text,
        flags=re.I,
    )

    # Remove simple bridge references if they were inserted in HTML.
    text = text.replace('/cybersoc-ui/cybersoc-command-bridge.js?v=prod-day1-day29', '')
    text = text.replace('/cybersoc-ui/cybersoc-command-bridge.js', '')

    # If a source component still renders the old floating overlay, hide it by removing obvious JSX blocks is risky.
    # Leave source components intact; runtime CSS below will kill known bridge IDs.

    if text != original:
        p.write_text(text)
        changed.append(str(p))

print("Changed files:")
for c in changed:
    print(c)
if not changed:
    print("No direct bridge script references found in source/static files.")
PY

echo
echo "=== 3. Add hard CSS kill-switch for old popup IDs/classes ==="

mkdir -p public

cat > public/cybersoc-remove-legacy-overlay.css <<'CSS'
/* CyberSOC legacy Management Center overlay kill-switch */
#cybersoc-management-fab,
#cybersoc-management-strip,
.cybersoc-sidebar-management-link,
a[href="/cybersoc-management/"],
a[href="/cybersoc-management"],
button[onclick*="cybersoc-management"],
button[id*="cybersoc-management"],
div[id*="cybersoc-management-strip"],
div[id*="cybersoc-management-fab"] {
  display: none !important;
  visibility: hidden !important;
  pointer-events: none !important;
}
CSS

echo
echo "=== 4. Ensure CSS is loaded by index.html if public/index pattern exists ==="

python3 - <<'PY'
from pathlib import Path
import re

for p in [Path("index.html"), Path("public/index.html")]:
    if not p.exists():
        continue

    text = p.read_text(errors="ignore")
    if "cybersoc-remove-legacy-overlay.css" not in text:
        text = text.replace(
            "</head>",
            '<link rel="stylesheet" href="/cybersoc-remove-legacy-overlay.css">\n</head>'
        )
        p.write_text(text)
        print(f"Injected overlay kill CSS into {p}")
PY

echo
echo "=== 5. Build frontend ==="
npm run build

echo
echo "=== 6. Recreate frontend container ==="

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  up -d --force-recreate frontend

echo "Waiting for frontend..."
sleep 10

echo
echo "=== 7. Verify root and check popup references in running container ==="

curl -k -s -o /tmp/cybersoc-root.out \
  -w "root HTTP %{http_code} bytes %{size_download}\n" \
  https://127.0.0.1/ || true

docker exec cybersoc-platform-frontend-1 sh -lc '
echo "Searching running frontend for legacy overlay references..."
grep -Rni "cybersoc-management-fab\|cybersoc-management-strip\|cybersoc-command-bridge" /usr/share/nginx/html 2>/dev/null | head -50 || true
'

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Popup removal completed."
echo "Review log: $LATEST"
echo "Open: https://10.50.35.186/"
echo "============================================================"
