#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/siem-soar-wazuh-ui"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/verify-siem-soar-wazuh-ui-latest.log"
SUMMARY="$OUT_DIR/verify-siem-soar-wazuh-ui-summary.txt"

exec > >(tee -a "$LOG") 2>&1

PASS=0
WARN=0
FAIL=0

pass(){ echo "PASS: $1"; PASS=$((PASS+1)); }
warn(){ echo "WARN: $1"; WARN=$((WARN+1)); }
fail(){ echo "FAIL: $1"; FAIL=$((FAIL+1)); }

echo "============================================================"
echo "Verify CyberSOC Wazuh SIEM/SOAR UI"
echo "============================================================"

if docker ps --format '{{.Names}}' | grep -qx cybersoc-siem-soar-wazuh-ui; then
  pass "New SIEM/SOAR UI container is running"
else
  fail "New SIEM/SOAR UI container is not running"
fi

if docker ps --format '{{.Names}}' | grep -qx cybersoc-platform-frontend-1; then
  pass "Existing CyberSOC frontend container is still running"
else
  warn "Existing CyberSOC frontend container name not found"
fi

CODE_NEW="$(curl -s -o /tmp/siem-soar-ui.out -w "%{http_code}" http://127.0.0.1:8088/ || true)"
echo "New UI HTTP $CODE_NEW"
if [ "$CODE_NEW" = "200" ]; then
  pass "New UI responds on port 8088"
else
  fail "New UI did not return HTTP 200"
fi

if grep -q "CyberSOC Wazuh SIEM/SOAR Command Center" /tmp/siem-soar-ui.out; then
  pass "New UI title found"
else
  fail "New UI title not found"
fi

CODE_HEALTH="$(curl -s -o /tmp/siem-soar-health.out -w "%{http_code}" http://127.0.0.1:8088/healthz || true)"
echo "New UI healthz HTTP $CODE_HEALTH"
if [ "$CODE_HEALTH" = "200" ]; then
  pass "New UI health endpoint OK"
else
  warn "New UI health endpoint not OK"
fi

CODE_API="$(curl -s -o /tmp/siem-soar-api.out -w "%{http_code}" http://127.0.0.1:8088/api/health || true)"
echo "API proxy /api/health HTTP $CODE_API"
if [ "$CODE_API" = "200" ]; then
  pass "API proxy is working"
else
  warn "API proxy returned HTTP $CODE_API; UI will show truthful partial state"
fi

CODE_WAZUH="$(curl -s -o /tmp/wazuh-dashboard-from-host.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Wazuh Dashboard HTTP $CODE_WAZUH"
if [ "$CODE_WAZUH" = "200" ] || [ "$CODE_WAZUH" = "302" ]; then
  pass "Wazuh Dashboard reachable"
else
  warn "Wazuh Dashboard returned HTTP $CODE_WAZUH"
fi

if grep -RniE "password|secret|token|api_key" siem-soar-wazuh-ui 2>/dev/null | grep -vi "No fake\|No secrets\|passwords" >/tmp/siem-soar-secret-scan.out; then
  warn "Potential sensitive words found in UI files; review /tmp/siem-soar-secret-scan.out"
else
  pass "No obvious secrets found in UI files"
fi

cat > "$SUMMARY" <<SUMMARY
CyberSOC Wazuh SIEM/SOAR UI verification

PASS: $PASS
WARN: $WARN
FAIL: $FAIL

New UI:
http://10.50.35.186:8088/

Wazuh:
http://10.50.35.186:5601/

Existing UI:
https://10.50.35.186/

Log:
$LOG
SUMMARY

cat "$SUMMARY"

if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
