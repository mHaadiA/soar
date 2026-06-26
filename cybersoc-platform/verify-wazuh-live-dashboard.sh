#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-live-dashboard"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/wazuh-live-dashboard-fixed-verification-latest.log"
SUMMARY="$OUT_DIR/wazuh-live-dashboard-fixed-verification-latest-summary.txt"

exec > >(tee "$LOG") 2>&1

PASS=0
WARN=0
FAIL=0

pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
warn() { echo "WARN: $1"; WARN=$((WARN + 1)); }
fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

http_code() {
  if command -v curl >/dev/null 2>&1; then
    curl -k -s -o "$2" -w "%{http_code}" "$1" || true
    return
  fi

  python3 - "$1" "$2" <<'PY'
import ssl
import sys
import urllib.request

url = sys.argv[1]
outfile = sys.argv[2]
ctx = ssl._create_unverified_context()
code = 0
body = b''

try:
    with urllib.request.urlopen(url, context=ctx, timeout=12) as resp:
        code = resp.getcode() or 0
        body = resp.read()
except Exception as exc:
    if hasattr(exc, 'code'):
        code = exc.code
        body = exc.read() if hasattr(exc, 'read') else b''
    else:
        code = 0
        body = str(exc).encode()

with open(outfile, 'wb') as fh:
    fh.write(body)

print(code)
PY
}

container_running() {
  if command -v docker >/dev/null 2>&1; then
    docker ps --format '{{.Names}}' | grep -qx "$1"
    return $?
  fi

  python3 - "$1" <<'PY'
import json
import socket
import sys

target = sys.argv[1]
sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
try:
    sock.connect('/var/run/docker.sock')
except PermissionError:
    print('DOCKER_SOCKET_PERMISSION_DENIED')
    sys.exit(2)
except OSError:
    print('DOCKER_SOCKET_UNAVAILABLE')
    sys.exit(2)

sock.sendall(b"GET /containers/json HTTP/1.1\r\nHost: localhost\r\n\r\n")
data = b''
while True:
    chunk = sock.recv(65536)
    if not chunk:
        break
    data += chunk
sock.close()
body = data.split(b'\r\n\r\n', 1)[1]
containers = json.loads(body.decode())
running = any(target in (item.get('Names') or []) or f"/{target}" in (item.get('Names') or []) for item in containers)
sys.exit(0 if running else 1)
PY
}

echo "============================================================"
echo "Verify Wazuh Live Dashboard"
echo "============================================================"

echo
echo "=== 1. Containers ==="
LIVE_API_STATUS=0
UI_STATUS=0

if container_running 'cybersoc-wazuh-live-api'; then
  pass "Wazuh live API container is running"
else
  LIVE_API_STATUS=$?
  if [ "$LIVE_API_STATUS" -eq 2 ]; then
    warn "Could not inspect Wazuh live API container because Docker socket access is unavailable from this shell"
  else
    fail "Wazuh live API container is not running"
  fi
fi

if container_running 'cybersoc-siem-soar-wazuh-ui'; then
  pass "SIEM/SOAR UI container is running"
else
  UI_STATUS=$?
  if [ "$UI_STATUS" -eq 2 ]; then
    warn "Could not inspect SIEM/SOAR UI container because Docker socket access is unavailable from this shell"
  else
    fail "SIEM/SOAR UI container is not running"
  fi
fi

echo
echo "=== 2. Existing services still reachable ==="
EXISTING_CODE="$(http_code "https://127.0.0.1/" /tmp/wazuh-live-existing-ui.out)"
echo "Existing UI HTTP $EXISTING_CODE"
if [[ "$EXISTING_CODE" =~ ^(200|301|302)$ ]]; then
  pass "Existing CyberSOC UI on 443 still responds"
else
  fail "Existing CyberSOC UI on 443 did not respond as expected"
fi

DASHBOARD_CODE="$(http_code "http://127.0.0.1:5601/" /tmp/wazuh-live-dashboard.out)"
echo "Wazuh Dashboard HTTP $DASHBOARD_CODE"
if [[ "$DASHBOARD_CODE" =~ ^(200|302|401)$ ]] && ! grep -qi 'server is not ready yet' /tmp/wazuh-live-dashboard.out; then
  pass "Wazuh Dashboard still opens without readiness banner"
else
  fail "Wazuh Dashboard is not healthy on port 5601"
fi

echo
echo "=== 3. New UI and bridge endpoints ==="
UI_CODE="$(http_code "http://127.0.0.1:8088/" /tmp/wazuh-live-ui.out)"
echo "SIEM/SOAR UI HTTP $UI_CODE"
if [ "$UI_CODE" = "200" ]; then
  pass "New SIEM/SOAR UI on 8088 responds"
else
  fail "New SIEM/SOAR UI on 8088 failed"
fi

HEALTH_CODE="$(http_code "http://127.0.0.1:8088/wazuh-live-api/health" /tmp/wazuh-live-health.json)"
OVERVIEW_CODE="$(http_code "http://127.0.0.1:8088/wazuh-live-api/overview" /tmp/wazuh-live-overview.json)"
ALERTS_CODE="$(http_code "http://127.0.0.1:8088/wazuh-live-api/alerts" /tmp/wazuh-live-alerts.json)"
AGENTS_CODE="$(http_code "http://127.0.0.1:8088/wazuh-live-api/agents" /tmp/wazuh-live-agents.json)"

echo "Health HTTP $HEALTH_CODE"
echo "Overview HTTP $OVERVIEW_CODE"
echo "Alerts HTTP $ALERTS_CODE"
echo "Agents HTTP $AGENTS_CODE"

[ "$HEALTH_CODE" = "200" ] && pass "/wazuh-live-api/health responds" || fail "/wazuh-live-api/health failed"
[ "$OVERVIEW_CODE" = "200" ] && pass "/wazuh-live-api/overview responds" || fail "/wazuh-live-api/overview failed"
[ "$ALERTS_CODE" = "200" ] && pass "/wazuh-live-api/alerts responds" || fail "/wazuh-live-api/alerts failed"
[ "$AGENTS_CODE" = "200" ] && pass "/wazuh-live-api/agents responds" || fail "/wazuh-live-api/agents failed"

echo
echo "=== 4. JSON contract and sanitization ==="
if python3 - <<'PY'
import json
import pathlib
import sys

checks = [
    (pathlib.Path('/tmp/wazuh-live-health.json'), ['data', 'checks']),
    (pathlib.Path('/tmp/wazuh-live-overview.json'), ['data', 'health', 'alerts', 'agents', 'soc', 'links']),
    (pathlib.Path('/tmp/wazuh-live-alerts.json'), ['data', 'alerts']),
    (pathlib.Path('/tmp/wazuh-live-agents.json'), ['data', 'agents']),
]

bad_terms = ('password', 'token', 'secret')
errors = []

def walk(node, trail='root'):
    if isinstance(node, dict):
        for key, value in node.items():
            key_lower = str(key).lower()
            if any(term in key_lower for term in bad_terms):
                errors.append(f'sensitive key detected at {trail}.{key}')
            walk(value, f'{trail}.{key}')
    elif isinstance(node, list):
        for idx, value in enumerate(node):
            walk(value, f'{trail}[{idx}]')
    elif isinstance(node, str):
        text = node.lower()
        if any(term in text for term in bad_terms):
            errors.append(f'sensitive string detected at {trail}')

for path, required in checks:
    try:
        data = json.loads(path.read_text())
    except Exception as exc:
        errors.append(f'cannot parse {path}: {exc}')
        continue

    current = data
    for key in required:
        if not isinstance(current, dict) or key not in current:
            errors.append(f'missing key {key} in {path}')
            break
        current = current[key]

    walk(data)

if errors:
    print('\n'.join(errors))
    sys.exit(1)
PY
then
  pass "Bridge JSON responses are sanitized and contain expected sections"
else
  fail "Bridge JSON responses failed contract/sanitization checks"
fi

echo
echo "=== 5. UI source safety ==="
if grep -RniE 'opensearch\.password|api_password|authorization: basic|wazuh-wui|secretpassword|bearer ' siem-soar-wazuh-ui 2>/dev/null >/tmp/wazuh-live-ui-secret-scan.out; then
  fail "Potential secret handling found in browser-served UI files"
  sed -n '1,40p' /tmp/wazuh-live-ui-secret-scan.out || true
else
  pass "No hardcoded Wazuh credentials or token handling found in browser UI files"
fi

echo
echo "=== 6. Truthfulness checks ==="
if grep -q 'Mission Control' /tmp/wazuh-live-ui.out && grep -q 'wazuh-live-api' siem-soar-wazuh-ui/app.js; then
  pass "UI is wired to the live Wazuh bridge"
else
  fail "UI does not appear wired to the live Wazuh bridge"
fi

if grep -q '"source"' /tmp/wazuh-live-overview.json && grep -q '"endpointChecked"' /tmp/wazuh-live-overview.json && grep -q '"generatedAt"' /tmp/wazuh-live-overview.json; then
  pass "Overview exposes source, endpoint, and generatedAt metadata"
else
  fail "Overview is missing truthfulness metadata"
fi

if grep -q '"severityDistribution"' /tmp/wazuh-live-alerts.json && grep -q '"topRecentAgents"' /tmp/wazuh-live-agents.json; then
  pass "Alerts and agent payloads include live Wazuh detail sections"
else
  warn "Some live detail sections are missing from alerts/agents payloads"
fi

cat > "$SUMMARY" <<SUMMARY
Wazuh Live Dashboard verification

PASS: $PASS
WARN: $WARN
FAIL: $FAIL

URLs
- Existing CyberSOC UI: https://10.50.35.186/
- Wazuh Dashboard: http://10.50.35.186:5601/
- SIEM/SOAR UI: http://10.50.35.186:8088/
- Bridge health: http://10.50.35.186:8088/wazuh-live-api/health
- Bridge overview: http://10.50.35.186:8088/wazuh-live-api/overview

Log
- $LOG
SUMMARY

echo
cat "$SUMMARY"

[ "$FAIL" -eq 0 ] || exit 1
