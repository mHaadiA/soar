#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-console"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/wazuh-working-final-verification-latest.log"
SUMMARY="$OUT_DIR/wazuh-working-final-verification-summary.txt"

exec > >(tee -a "$LOG") 2>&1

PASS=0
WARN=0
FAIL=0

check_pass() {
  echo "PASS: $1"
  PASS=$((PASS + 1))
}

check_warn() {
  echo "WARN: $1"
  WARN=$((WARN + 1))
}

check_fail() {
  echo "FAIL: $1"
  FAIL=$((FAIL + 1))
}

echo "============================================================"
echo "Final Wazuh Working Verification"
echo "============================================================"

echo
echo "=== 1. Wazuh containers ==="
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|indexer|manager' || true

for c in cybersoc-platform-wazuh-indexer-1 cybersoc-wazuh-manager-1 cybersoc-wazuh-dashboard-1; do
  if docker ps --format '{{.Names}}' | grep -qx "$c"; then
    check_pass "$c is running"
  else
    check_fail "$c is not running"
  fi
done

echo
echo "=== 2. Wazuh Indexer unauthenticated check ==="

INDEXER_CODE="$(curl -k -s -o /tmp/wazuh-indexer-final.out -w "%{http_code}" https://127.0.0.1:9200/ || true)"
echo "Indexer HTTP $INDEXER_CODE"
cat /tmp/wazuh-indexer-final.out || true
echo

if grep -qi "OpenSearch Security not initialized" /tmp/wazuh-indexer-final.out; then
  check_fail "Indexer security is still not initialized"
elif [ "$INDEXER_CODE" = "401" ]; then
  check_pass "Indexer is reachable and security is enabled"
elif [ "$INDEXER_CODE" = "200" ]; then
  check_warn "Indexer is reachable but unauthenticated access returned 200"
else
  check_fail "Unexpected Indexer HTTP code: $INDEXER_CODE"
fi

echo
echo "=== 3. Wazuh Manager API unauthenticated check ==="

MANAGER_CODE="$(curl -k -s -o /tmp/wazuh-manager-final.out -w "%{http_code}" https://127.0.0.1:55000/ || true)"
echo "Manager API HTTP $MANAGER_CODE"
cat /tmp/wazuh-manager-final.out || true
echo

if [ "$MANAGER_CODE" = "401" ]; then
  check_pass "Manager API is reachable and requires authentication"
elif [ "$MANAGER_CODE" = "200" ]; then
  check_warn "Manager API is reachable but root endpoint returned 200"
else
  check_fail "Unexpected Manager API HTTP code: $MANAGER_CODE"
fi

echo
echo "=== 4. Wazuh Dashboard check ==="

DASH_CODE="$(curl -s -o /tmp/wazuh-dashboard-final.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Dashboard HTTP $DASH_CODE"
head -c 1000 /tmp/wazuh-dashboard-final.out || true
echo

if grep -qi "Wazuh dashboard server is not ready yet" /tmp/wazuh-dashboard-final.out; then
  check_fail "Dashboard still says server is not ready yet"
elif [ "$DASH_CODE" = "200" ] || [ "$DASH_CODE" = "302" ] || [ "$DASH_CODE" = "401" ]; then
  check_pass "Dashboard is reachable and no longer showing not-ready message"
else
  check_fail "Unexpected Dashboard HTTP code: $DASH_CODE"
fi

echo
echo "=== 5. Dashboard important logs ==="

IMPORTANT_LOGS="$(docker logs --tail 300 cybersoc-wazuh-dashboard-1 2>&1 | grep -Ei 'fatal|security_exception|authentication failed|No living|ECONNREFUSED|not ready|certificate verify failed|unable to get local issuer' || true)"

if [ -n "$IMPORTANT_LOGS" ]; then
  echo "$IMPORTANT_LOGS"
  check_warn "Dashboard logs contain warnings/errors. Review above."
else
  check_pass "No critical dashboard log errors found"
fi

echo
echo "=== 6. Optional authenticated Indexer check if credentials are exported ==="

if [ -n "${INDEXER_USERNAME:-}" ] && [ -n "${INDEXER_PASSWORD:-}" ]; then
  AUTH_CODE="$(curl -k -s -u "$INDEXER_USERNAME:$INDEXER_PASSWORD" -o /tmp/wazuh-indexer-auth-final.out -w "%{http_code}" https://127.0.0.1:9200/_cluster/health?pretty || true)"
  echo "Authenticated Indexer cluster health HTTP $AUTH_CODE"
  cat /tmp/wazuh-indexer-auth-final.out || true
  echo

  if [ "$AUTH_CODE" = "200" ]; then
    check_pass "Authenticated Indexer health check succeeded"
  else
    check_warn "Authenticated Indexer check failed with HTTP $AUTH_CODE"
  fi
else
  check_warn "INDEXER_USERNAME / INDEXER_PASSWORD not exported; skipped authenticated Indexer check"
fi

echo
echo "=== 7. Optional authenticated Wazuh API check if credentials are exported ==="

if [ -n "${API_USERNAME:-}" ] && [ -n "${API_PASSWORD:-}" ]; then
  API_CODE="$(curl -k -s -u "$API_USERNAME:$API_PASSWORD" -o /tmp/wazuh-api-auth-final.out -w "%{http_code}" https://127.0.0.1:55000/security/user/authenticate || true)"
  echo "Authenticated Wazuh API HTTP $API_CODE"
  head -c 500 /tmp/wazuh-api-auth-final.out || true
  echo

  if [ "$API_CODE" = "200" ]; then
    check_pass "Authenticated Wazuh API check succeeded"
  else
    check_warn "Authenticated Wazuh API check failed with HTTP $API_CODE"
  fi
else
  check_warn "API_USERNAME / API_PASSWORD not exported; skipped authenticated Wazuh API check"
fi

echo
echo "=== 8. Write summary ==="

cat > "$SUMMARY" <<SUMMARY
Wazuh verification summary

PASS: $PASS
WARN: $WARN
FAIL: $FAIL

Expected healthy unauthenticated responses:
- Indexer: 401 Unauthorized
- Manager API: 401 Unauthorized
- Dashboard: 200 or 302, but must not say "server is not ready yet"

Observed:
- Indexer HTTP: $INDEXER_CODE
- Manager API HTTP: $MANAGER_CODE
- Dashboard HTTP: $DASH_CODE

Dashboard URL:
http://10.50.35.186:5601/

Log:
$LOG
SUMMARY

cat "$SUMMARY"

echo
echo "============================================================"
if [ "$FAIL" -eq 0 ]; then
  echo "Wazuh verification completed successfully."
else
  echo "Wazuh verification found failures."
fi
echo "Summary: $SUMMARY"
echo "Log: $LOG"
echo "============================================================"

if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
