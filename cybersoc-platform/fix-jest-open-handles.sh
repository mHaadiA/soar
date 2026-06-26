#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
BACKUP_DIR="backups/jest-open-handles-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Fix Jest open handles: Syslog UDP socket + vulnerability interval"
echo "============================================================"

FILES=(
  "backend/src/server.js"
  "backend/src/services/SyslogService.js"
  "backend/src/services/VulnerabilityBaselineService.js"
)

for f in "${FILES[@]}"; do
  if [ -f "$f" ]; then
    cp "$f" "$BACKUP_DIR/$(basename "$f").bak"
    echo "Backed up: $f"
  else
    echo "MISSING: $f"
  fi
done

echo
echo "=== 1. Patch server.js to skip background services during Jest ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("backend/src/server.js")
s = p.read_text()
original = s

# Add a clear test-mode helper if not present.
if "const isTestRuntime" not in s:
    # Insert after requires/import block, near top after last const require in first 80 lines.
    lines = s.splitlines()
    insert_at = 0
    for i, line in enumerate(lines[:90]):
        if line.strip().startswith("const ") and "require(" in line:
            insert_at = i + 1
    lines.insert(insert_at, "const isTestRuntime = process.env.NODE_ENV === 'test' || Boolean(process.env.JEST_WORKER_ID);")
    s = "\n".join(lines) + "\n"

# Wrap service starts that create UDP sockets/timers.
replacements = {
    "syslogService.start();": "if (!isTestRuntime) syslogService.start();",
    "vulnerabilityBaselineService.start();": "if (!isTestRuntime) vulnerabilityBaselineService.start();",
    "playbookService.start();": "if (!isTestRuntime) playbookService.start();",
}

for old, new in replacements.items():
    s = s.replace(old, new)

# Avoid accidental double wrapping.
s = s.replace("if (!isTestRuntime) if (!isTestRuntime) syslogService.start();", "if (!isTestRuntime) syslogService.start();")
s = s.replace("if (!isTestRuntime) if (!isTestRuntime) vulnerabilityBaselineService.start();", "if (!isTestRuntime) vulnerabilityBaselineService.start();")
s = s.replace("if (!isTestRuntime) if (!isTestRuntime) playbookService.start();", "if (!isTestRuntime) playbookService.start();")

if s != original:
    p.write_text(s)
    print("Patched server.js")
else:
    print("No server.js change needed")

PY

echo
echo "=== 2. Patch SyslogService UDP socket to unref and support stop ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("backend/src/services/SyslogService.js")
s = p.read_text()
original = s

# Add unref after socket creation if not already present.
s = s.replace(
    "this.udpServer = dgram.createSocket('udp4');",
    "this.udpServer = dgram.createSocket('udp4');\n    if (typeof this.udpServer.unref === 'function') this.udpServer.unref();"
)

s = s.replace(
    'this.udpServer = dgram.createSocket("udp4");',
    'this.udpServer = dgram.createSocket("udp4");\n    if (typeof this.udpServer.unref === "function") this.udpServer.unref();'
)

# Add stop method before module.exports if missing.
if "stop()" not in s:
    stop_method = """
  stop() {
    if (this.udpServer) {
      try {
        this.udpServer.close();
      } catch (_) {}
      this.udpServer = null;
    }

    if (this.tcpServer) {
      try {
        this.tcpServer.close();
      } catch (_) {}
      this.tcpServer = null;
    }
  }

"""
    idx = s.rfind("\n}")
    if idx != -1:
        s = s[:idx] + "\n" + stop_method + s[idx:]

if s != original:
    p.write_text(s)
    print("Patched SyslogService.js")
else:
    print("No SyslogService.js change needed")

PY

echo
echo "=== 3. Patch VulnerabilityBaselineService interval to unref and support stop ==="

python3 - <<'PY'
from pathlib import Path
import re

p = Path("backend/src/services/VulnerabilityBaselineService.js")
s = p.read_text()
original = s

# Add unref after setInterval block if not already present.
if "this.interval.unref" not in s:
    s = re.sub(
        r"(this\.interval\s*=\s*setInterval\(\(\)\s*=>\s*\{[\s\S]*?\}\s*,\s*[^)]*\);)",
        r"\1\n    if (this.interval && typeof this.interval.unref === 'function') this.interval.unref();",
        s,
        count=1,
    )

# Add stop method before class closing brace if missing.
if "stop()" not in s:
    stop_method = """
  stop() {
    if (this.interval) {
      clearInterval(this.interval);
      this.interval = null;
    }
  }

"""
    idx = s.rfind("\n}")
    if idx != -1:
        s = s[:idx] + "\n" + stop_method + s[idx:]

if s != original:
    p.write_text(s)
    print("Patched VulnerabilityBaselineService.js")
else:
    print("No VulnerabilityBaselineService.js change needed")

PY

echo
echo "=== 4. Syntax checks ==="
node -c backend/src/server.js
node -c backend/src/services/SyslogService.js
node -c backend/src/services/VulnerabilityBaselineService.js

echo
echo "=== 5. Run open-handle targeted test ==="
cd backend

BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/soc.test.js src/server.test.js --runInBand --detectOpenHandles

echo
echo "=== 6. Run full backend tests ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

echo
echo "============================================================"
echo "Jest open-handle fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
