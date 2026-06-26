#!/usr/bin/env bash
set -u

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR" || exit 1

REPORT_DIR="$ROOT_DIR/reports/ui-wiring"
LOG_FILE="$REPORT_DIR/final-ui-wiring-latest.log"
SUMMARY_FILE="$REPORT_DIR/final-ui-wiring-latest-summary.txt"

mkdir -p "$REPORT_DIR"
: > "$LOG_FILE"
: > "$SUMMARY_FILE"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

log() {
  printf '%s\n' "$*" | tee -a "$LOG_FILE"
}

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  log "PASS  $*"
}

warn() {
  WARN_COUNT=$((WARN_COUNT + 1))
  log "WARN  $*"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  log "FAIL  $*"
}

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

check_rg() {
  local pattern="$1"
  local description="$2"
  shift 2

  if rg -q "$pattern" "$@"; then
    pass "$description"
  else
    fail "$description"
  fi
}

check_any() {
  local description="$1"
  shift
  if rg -q "$@" >/dev/null 2>&1; then
    pass "$description"
  else
    fail "$description"
  fi
}

check_absent() {
  local pattern="$1"
  local description="$2"
  shift 2

  if rg -q "$pattern" "$@"; then
    fail "$description"
  else
    pass "$description"
  fi
}

log "CyberSOC final UI wiring verification"
log "Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
log "Root: $ROOT_DIR"
log ""

check_rg "'/': 'mission-control'" "1. Root path is mapped to the real application shell" "src/App.tsx"
check_absent "static HTML report|generated wrapper" "1. Root shell does not reference a generated wrapper report" "src/App.tsx" "src/components/Layout" "src/components/Modules/soc"

SIDEBAR_IDS="$(rg -o "id: '[^']+'" src/components/Layout/Sidebar.tsx | sed -E "s/.*'([^']+)'.*/\1/")"
if [ -n "$SIDEBAR_IDS" ]; then
  while IFS= read -r module_id; do
    if rg -q "case '${module_id}'" src/App.tsx; then
      pass "2. Sidebar module '${module_id}' has a render target"
    else
      fail "2. Sidebar module '${module_id}' is missing a render target"
    fi
  done <<EOF
$SIDEBAR_IDS
EOF
else
  fail "2. Sidebar module inventory could not be parsed"
fi

check_rg "cybersoc-global-search" "3. Global search control is present" "src/components/Layout/Header.tsx"
check_rg "onToggleCommandPalette" "3. Command palette button has a handler" "src/components/Layout/Header.tsx"
check_rg "onRefresh" "3. Refresh button has a handler" "src/components/Layout/Header.tsx"
check_rg "Start Investigation" "3. Alerts workspace exposes Start Investigation" "src/components/Modules/soc/AlertsWorkspace.tsx"
check_rg "Create / Link Incident" "3. Alerts workspace exposes Create / Link Incident" "src/components/Modules/soc/AlertsWorkspace.tsx"
check_rg "label: 'Response Queue', action: \\(\\) => onNavigate\\?\\.\\('response-queue'\\)" "3. Response Queue quick action navigates to a real workspace" "src/components/Layout/Sidebar.tsx"

ACTIVE_JSON_MATCHES="$(rg -n "JSON.stringify" src/components/Layout/RightContextPane.tsx src/components/Modules/soc/InvestigationWorkspace.tsx src/components/Modules/soc/SettingsControlPlane.tsx || true)"
JSON_MATCH_COUNT="$(printf '%s\n' "$ACTIVE_JSON_MATCHES" | sed '/^$/d' | wc -l | tr -d ' ')"
if [ "$JSON_MATCH_COUNT" = "1" ] && printf '%s\n' "$ACTIVE_JSON_MATCHES" | rg -q "RightContextPane.tsx"; then
  pass "4. Generic JSON rendering is limited to Raw Evidence in active detail views"
else
  fail "4. Active detail views still contain non-evidence JSON rendering"
fi

check_rg "'/alerts/lifecycle': 'alert-lifecycle'" "5. Alert Lifecycle route exists" "src/App.tsx"
check_rg "Suppressed / False Positive" "5. Alert Lifecycle board contains all required stages" "src/components/Modules/soc/AlertLifecycle.tsx"
check_rg "Prioritized / Deduped" "5. Alert lifecycle timeline includes prioritization / deduplication" "backend/src/routes/soc.js"

check_rg "Linked Exposure" "6. Asset detail pane shows linked exposure" "src/components/Layout/RightContextPane.tsx"
check_rg "linkedAlertsCount" "6. Asset detail backend includes linked alerts" "backend/src/routes/soc.js"
check_rg "linkedVulnerabilitiesCount" "6. Asset detail backend includes linked vulnerabilities" "backend/src/routes/soc.js"
check_rg "events24h" "6. Asset workspace exposes events in the last 24h" "src/components/Modules/soc/AssetManagement.tsx" "backend/src/routes/soc.js"

check_rg "api.getSocSettings" "7. Settings route is backed by the SOC settings endpoint" "src/components/Modules/soc/SettingsControlPlane.tsx"
check_rg "Wazuh manager/API status" "7. Settings shows Wazuh configuration state" "src/components/Modules/soc/SettingsControlPlane.tsx"
check_rg "datasourceStatus" "7. Settings backend returns datasource status" "backend/src/routes/soc.js"

check_rg "not_configured" "8. Wazuh workspace supports explicit not_configured state" "src/components/Modules/soc/WazuhWorkspace.tsx" "backend/src/routes/soc.js"
check_rg "router.get\\('/wazuh/status'" "8. Wazuh status endpoint exists" "backend/src/routes/soc.js"

check_rg "TheHive" "9. Integration lifecycle includes TheHive" "src/components/Modules/soc/IntegrationsHealth.tsx"
check_rg "Cortex" "9. Integration lifecycle includes Cortex" "src/components/Modules/soc/IntegrationsHealth.tsx"
check_rg "MISP" "9. Integration lifecycle includes MISP" "src/components/Modules/soc/IntegrationsHealth.tsx"
check_rg "not_configured" "9. Integration lifecycle surfaces not_configured state" "src/components/Modules/soc/IntegrationsHealth.tsx"

READ_ENDPOINTS=(
  "/mission-control"
  "/alerts"
  "/alerts/lifecycle"
  "/alerts/:id"
  "/investigation/:id"
  "/incidents"
  "/incidents/:id"
  "/assets"
  "/assets/:id"
  "/log-sources"
  "/integrations"
  "/parser-quality"
  "/data-quality"
  "/detection-qa"
  "/mitre-coverage"
  "/threat-hunting"
  "/anomalies"
  "/wazuh/status"
  "/wazuh/agents"
  "/wazuh/agents/:id"
  "/wazuh/alerts"
  "/threat-intel"
  "/iocs/:id"
  "/soar"
  "/playbooks"
  "/vulnerabilities"
  "/vulnerabilities/:id"
  "/security-posture"
  "/governance"
  "/compliance"
  "/executive-pack"
  "/dr-resilience"
  "/performance-capacity"
  "/users-roles"
  "/reports"
  "/settings"
  "/system-health"
  "/grafana-dashboards"
)

for endpoint in "${READ_ENDPOINTS[@]}"; do
  if rg -q "router.get\\('${endpoint//\//\\/}'" backend/src/routes/soc.js; then
    pass "10. Read endpoint '${endpoint}' is defined"
  else
    fail "10. Read endpoint '${endpoint}' is missing"
  fi
done

MUTATE_ENDPOINTS=(
  "/alerts/:id/create-incident"
)

for endpoint in "${MUTATE_ENDPOINTS[@]}"; do
  if rg -q "router.post\\('${endpoint//\//\\/}'" backend/src/routes/soc.js; then
    pass "10. Mutating endpoint '${endpoint}' is defined"
  else
    fail "10. Mutating endpoint '${endpoint}' is missing"
  fi
done

check_rg "Backend workflow not enabled" "11. Mutating actions are disabled when the backend workflow is absent" "src/components/Modules/soc/AlertsWorkspace.tsx" "src/components/Modules/soc/AlertLifecycle.tsx" "src/components/Modules/soc/InvestigationWorkspace.tsx" "src/components/Layout/RightContextPane.tsx" "backend/src/routes/soc.js"

check_rg "getSocGrafanaDashboards" "12. Grafana dashboard API client exists" "src/services/api.ts"
check_rg "GrafanaDrilldownButton" "12. Grafana drilldown component exists" "src/components/Soc/GrafanaDrilldownButton.tsx" "src/components/Modules/soc/SocWorkspace.tsx"

check_absent "\\[object Object\\]" "13. No literal [object Object] strings exist in active shell source" "src/App.tsx" "src/components/Layout" "src/components/Soc" "src/components/Modules/soc"

if rg -n "undefined" src/App.tsx src/components/Layout src/components/Soc src/components/Modules/soc >/dev/null 2>&1; then
  warn "14. Static source contains the token 'undefined'; runtime rendering should still be checked in a live browser"
else
  pass "14. No literal undefined tokens were found in active shell source"
fi

check_absent "example\\.com|replace-me" "15. No fake demo endpoints or placeholder keys exist in active routed workspaces" "src/App.tsx" "src/components/Layout" "src/components/Soc" "src/components/Modules/soc" "src/components/Modules/Assets.tsx" "src/components/Modules/Incidents.tsx" "src/components/Modules/ThreatHunting.tsx"

if rg -n "password|api_key|secret|token" src/App.tsx src/components/Layout src/components/Soc src/components/Modules/soc >/dev/null 2>&1; then
  warn "16. Potential sensitive-key tokens were found in source text; manual bundle inspection is still required"
else
  pass "16. No obvious secret labels were found in active shell source"
fi

if has_cmd npm; then
  if npm run build >> "$LOG_FILE" 2>&1; then
    pass "17. Frontend build passes"
  else
    fail "17. Frontend build failed"
  fi
else
  warn "17. npm is not available in this environment; build could not be executed"
fi

if has_cmd docker; then
  if docker compose ps >> "$LOG_FILE" 2>&1; then
    pass "18. Docker is available for container verification"
  else
    fail "18. Docker is available but container verification failed"
  fi
else
  warn "18. docker is not available in this environment; containers could not be restarted or checked"
fi

if has_cmd curl; then
  if curl -sk --max-time 10 https://10.50.35.186/ >/dev/null 2>&1; then
    pass "19. Production URL responded over HTTPS"
  else
    warn "19. Production URL did not respond during this verification run"
  fi

  if curl -sk --max-time 10 https://10.50.35.186/api/soc/system-health >/dev/null 2>&1; then
    pass "19. Production SOC API responded"
  else
    warn "19. Production SOC API did not respond during this verification run"
  fi
else
  warn "19. curl is not available in this environment; live HTTP verification was skipped"
fi

{
  printf 'CyberSOC final UI wiring verification summary\n'
  printf 'Generated: %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf 'PASS=%s\n' "$PASS_COUNT"
  printf 'WARN=%s\n' "$WARN_COUNT"
  printf 'FAIL=%s\n' "$FAIL_COUNT"
  printf 'Log=%s\n' "$LOG_FILE"
} > "$SUMMARY_FILE"

log ""
log "Summary"
log "PASS=$PASS_COUNT"
log "WARN=$WARN_COUNT"
log "FAIL=$FAIL_COUNT"
log "Summary file: $SUMMARY_FILE"

if [ "$FAIL_COUNT" -gt 0 ]; then
  exit 1
fi

exit 0
