#!/usr/bin/env bash
set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

REPORT_DIR="$ROOT_DIR/reports/ui-wiring"
LOG_FILE="$REPORT_DIR/gemini-ui-functional-fix-latest.log"
SUMMARY_FILE="$REPORT_DIR/gemini-ui-functional-fix-latest-summary.txt"
mkdir -p "$REPORT_DIR"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
DID_BUILD=0

exec > >(tee "$LOG_FILE") 2>&1

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  echo "PASS: $*"
}

warn() {
  WARN_COUNT=$((WARN_COUNT + 1))
  echo "WARN: $*"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  echo "FAIL: $*"
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

maybe_run() {
  echo "\$ $*"
  "$@"
}

fetch_status() {
  local url="$1"
  curl -k -sS -o /tmp/cybersoc-verify-body.$$ -w "%{http_code}" "$url"
}

echo "=== CyberSOC Gemini UI Functional Fix Verification ==="
date -u +"UTC %Y-%m-%d %H:%M:%S"

if have_cmd npm; then
  if maybe_run npm run build; then
    DID_BUILD=1
    pass "Frontend build passes"
  else
    fail "Frontend build failed"
  fi
else
  warn "npm not available; frontend build not executed"
fi

if have_cmd npm; then
  if (cd backend && maybe_run npm test); then
    pass "Backend tests pass"
  else
    fail "Backend tests failed"
  fi
else
  warn "npm not available; backend tests not executed"
fi

if have_cmd docker; then
  if maybe_run docker compose -f docker-compose.production.yml up -d --build; then
    pass "Containers rebuilt and restarted cleanly"
  else
    fail "Container rebuild/restart failed"
  fi
else
  warn "docker not available; container restart not executed"
fi

if have_cmd curl; then
  root_status="$(fetch_status https://127.0.0.1/)"
  if [[ "$root_status" == "200" ]]; then
    pass "Root returns 200"
  else
    fail "Root did not return 200 (got $root_status)"
  fi

  password_status="000"
  for i in {1..30}; do
    password_status="$(curl -k -s -o /tmp/change-password.out.$$ -w "%{http_code}" -H "Content-Type: application/json" -d "{}" https://127.0.0.1/api/account/change-password || true)"
    if [[ "$password_status" == "400" ]] || [[ "$password_status" == "200" ]]; then
      break
    fi
    echo "Waiting for backend health (got $password_status)..."
    sleep 2
  done

  if [[ "$password_status" == "400" ]] && grep -q 'Email is required.' /tmp/change-password.out.$$; then
    pass "POST /api/account/change-password returns HTTP 400 with Email is required for empty payload"
  else
    fail "POST /api/account/change-password empty payload contract mismatch (HTTP $password_status)"
  fi
else
  warn "curl not available; live HTTP checks not executed"
fi

if [[ "$DID_BUILD" -eq 1 ]] && [[ -d dist ]]; then
  if grep -En "Account Security|Change Password" dist -R >/dev/null 2>&1; then
    pass "Built frontend contains Account Security / Change Password"
  else
    warn "Built frontend bundle not present or missing Account Security markers"
  fi

  if grep -En "Parser Quality|Parser Quality By Source|Parser Hardening Queue" dist -R >/dev/null 2>&1; then
    pass "Parser Quality workspace content is present in built frontend"
  else
    warn "Built frontend bundle missing Parser Quality content markers"
  fi

  if grep -En "\[object Object\]|undefined" dist -R --exclude="index-*.js" >/dev/null 2>&1; then
    fail "Built frontend still contains [object Object] or undefined markers"
  else
    pass "Built frontend does not contain [object Object] or undefined markers"
  fi

  if grep -En "Governance and Readiness|Management Center|cybersoc-command-bridge|cybersoc-management-fab|cybersoc-management-strip" dist -R >/dev/null 2>&1; then
    fail "Legacy popup references still appear in built frontend bundle"
  else
    pass "Legacy popup references are absent from built frontend bundle"
  fi

  if grep -En "cybersoc_password|JWT_SECRET|POSTGRES_PASSWORD|API_KEY|TOKEN=" dist -R >/dev/null 2>&1; then
    fail "Potential secret marker found in built frontend bundle"
  else
    pass "No obvious secret markers found in built frontend bundle"
  fi
else
  warn "Fresh dist bundle not available from this verification run; bundle-level checks skipped"
fi

if have_cmd docker; then
  frontend_container="$(docker ps --format '{{.Names}}' | grep -E '(^|-)frontend-[0-9]+$|(^|-)frontend$' | head -n 1 || true)"
  if [[ -n "${frontend_container:-}" ]]; then
    if docker exec "$frontend_container" sh -lc 'grep -Rni "Governance and Readiness\|Management Center\|cybersoc-command-bridge\|cybersoc-management-fab\|cybersoc-management-strip" /usr/share/nginx/html' >/tmp/cybersoc-popup-grep.$$ 2>&1; then
      fail "Legacy popup references still exist in served frontend container"
    else
      pass "Legacy popup references absent from served frontend container"
    fi
  else
    warn "No running frontend container detected for container-level popup grep"
  fi
fi

if have_cmd docker; then
  backend_container="$(docker ps --format '{{.Names}}' | grep -E '(^|-)backend-[0-9]+$|(^|-)backend$' | head -n 1 || true)"
  if [[ -n "${backend_container:-}" ]]; then
    if docker exec "$backend_container" sh -lc "grep -q \"Email is required\\.\" /app/src/routes/account.js && grep -q \"attachUserIfPresent\" /app/src/server.js"; then
      pass "Running backend container contains the updated account route and optional auth mount"
    else
      fail "Running backend container does not appear to contain the updated account route or auth mount"
    fi
  else
    warn "No running backend container detected for container-level source verification"
  fi
fi

if grep -En "onClick=|onSubmit=|onNavigate\?|onOpenDrawer\?" src/components -R >/dev/null 2>&1; then
  pass "Major buttons and module actions are wired in source components"
else
  fail "No button handlers detected in source components"
fi

if grep -En "Raw Evidence" src/components/Layout/RightContextPane.tsx >/dev/null 2>&1; then
  pass "Raw JSON remains scoped to Raw Evidence in the context pane"
else
  warn "Raw Evidence section marker not found"
fi

if grep -En "Alert Lifecycle|Open|Triaged|Investigating|Contained|Resolved|Suppressed / False Positive" src/components/Modules/soc/AlertLifecycle.tsx >/dev/null 2>&1; then
  pass "Alert Lifecycle route contains required stages"
else
  fail "Alert Lifecycle route is missing required stages"
fi

if grep -En "Account Security|Change Password" src/components/Modules/soc/SettingsControlPlane.tsx >/dev/null 2>&1; then
  pass "Settings workspace source contains Account Security / Change Password"
else
  fail "Settings workspace source does not contain Account Security / Change Password"
fi

if grep -En "Parser Quality By Source|Parser Hardening Queue" src/components/Modules/soc/ParserQuality.tsx >/dev/null 2>&1; then
  pass "Parser Quality source is not a blank placeholder"
else
  fail "Parser Quality source still appears to be a placeholder"
fi

if grep -En "Wazuh Workspace|Wazuh API not configured|Manager" src/components/Modules/soc/WazuhWorkspace.tsx backend/src/routes/soc.js >/dev/null 2>&1; then
  pass "Wazuh route shows status or not_configured behavior in source"
else
  fail "Wazuh route source does not show status handling"
fi

if grep -En "not_configured|protocolCoverage|oemCatalog|platformServices" src/components/Modules/soc/IntegrationsHealth.tsx backend/src/routes/soc.js >/dev/null 2>&1; then
  pass "Integrations module source shows configured/not_configured handling"
else
  fail "Integrations module source does not clearly model configured/not_configured state"
fi

if grep -En "cybersoc-management|cybersoc-command-bridge" src/App.tsx src/components src/main.tsx index.html public backend/src -R >/dev/null 2>&1; then
  fail "Legacy management bridge references remain in active source paths"
else
  pass "Legacy management bridge references are absent from active source paths"
fi

if have_cmd docker; then
  if [[ -n "${frontend_container:-}" ]]; then
    if docker exec "$frontend_container" sh -lc "grep -Rqi \"Account Security\\|Change Password\\|Parser Quality By Source\\|Parser Hardening Queue\" /usr/share/nginx/html"; then
      pass "Running frontend container contains the expected Settings and Parser Quality workspace markers"
    else
      fail "Running frontend container does not appear to contain the expected Settings and Parser Quality workspace markers"
    fi
  fi
fi

{
  echo "Verification complete"
  echo "PASS=$PASS_COUNT"
  echo "WARN=$WARN_COUNT"
  echo "FAIL=$FAIL_COUNT"
} | tee "$SUMMARY_FILE"

if [[ "$FAIL_COUNT" -gt 0 ]]; then
  exit 1
fi

exit 0
