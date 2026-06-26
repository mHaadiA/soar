#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

OUT_DIR="reports/ui-wiring"
mkdir -p "$OUT_DIR"
LOG_FILE="$OUT_DIR/final-production-ui-latest.log"
SUMMARY_FILE="$OUT_DIR/final-production-ui-latest-summary.txt"

BASE_URL="${1:-https://10.50.35.186}"
API_BASE="${2:-$BASE_URL/api}"
AUTH_EMAIL="${AUTH_EMAIL:-admin@cybersoc.local}"
AUTH_PASSWORD="${AUTH_PASSWORD:-${INITIAL_ADMIN_PASSWORD:-}}"
AUTH_TOKEN=""

: > "$LOG_FILE"
: > "$SUMMARY_FILE"

log() {
  echo "[$(date -u +"%Y-%m-%dT%H:%M:%SZ")] $*" | tee -a "$LOG_FILE"
}

check_http() {
  local url="$1"
  local expected="$2"
  local code
  code=$(curl -k -s -o /tmp/cybersoc_ui_check.out -w "%{http_code}" "$url" || true)
  log "HTTP $url => $code"
  if [[ "$code" != "$expected" ]]; then
    log "WARN expected $expected for $url"
    return 1
  fi
  return 0
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log "WARN required command not found: $cmd"
    return 1
  fi
  return 0
}

extract_token() {
  local file="$1"
  sed -n 's/.*"token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$file" | head -n1
}

login_for_token() {
  if [[ -z "$AUTH_PASSWORD" ]]; then
    log "WARN AUTH_PASSWORD/INITIAL_ADMIN_PASSWORD not set; SOC API checks may return 401"
    return 1
  fi

  local payload
  payload=$(printf '{"email":"%s","password":"%s"}' "$AUTH_EMAIL" "$AUTH_PASSWORD")
  local code
  code=$(curl -k -s -o /tmp/cybersoc_ui_login.out -w "%{http_code}" \
    -H "Content-Type: application/json" \
    -d "$payload" \
    "$API_BASE/auth/login" || true)
  log "AUTH $API_BASE/auth/login => $code"
  if [[ "$code" != "200" ]]; then
    return 1
  fi

  AUTH_TOKEN=$(extract_token /tmp/cybersoc_ui_login.out)
  if [[ -z "$AUTH_TOKEN" ]]; then
    log "WARN login succeeded but token missing in response"
    return 1
  fi
  return 0
}

fails=0
warns=0

require_cmd curl || exit 1
if ! require_cmd rg; then
  log "WARN rg not found; dist/source text checks will be skipped"
fi

check_http "$BASE_URL/" "200" || fails=$((fails+1))
check_http "$API_BASE/health" "200" || warns=$((warns+1))
if ! login_for_token; then
  warns=$((warns+1))
fi

ENDPOINTS=(
  "mission-control/summary"
  "mission-control/priority-queues"
  "log-sources"
  "parser-quality"
  "detection-qa"
  "wazuh-endpoints"
  "vulnerabilities"
  "threat-intel"
  "soar"
  "governance"
  "compliance"
  "executive-pack"
  "dr-resilience"
  "performance-capacity"
  "reports"
  "grafana-dashboards"
)

for ep in "${ENDPOINTS[@]}"; do
  if [[ -n "$AUTH_TOKEN" ]]; then
    code=$(curl -k -s -o /tmp/cybersoc_ui_api.out -w "%{http_code}" -H "Authorization: Bearer $AUTH_TOKEN" "$API_BASE/soc/$ep" || true)
  else
    code=$(curl -k -s -o /tmp/cybersoc_ui_api.out -w "%{http_code}" "$API_BASE/soc/$ep" || true)
  fi
  log "API $ep => $code"
  if [[ "$code" != "200" ]]; then
    if [[ "$code" == "401" ]]; then
      log "WARN $ep unauthorized (token missing/invalid)"
    fi
    warns=$((warns+1))
    continue
  fi
  if ! grep -q '"success"' /tmp/cybersoc_ui_api.out; then
    warns=$((warns+1))
    log "WARN $ep missing success key"
  fi
  if [[ "$ep" == "grafana-dashboards" ]]; then
    if grep -q 'dashboard uid exceeds 40 chars' /tmp/cybersoc_ui_api.out; then
      warns=$((warns+1))
      log "WARN long Grafana UID detected"
    fi
  fi
  if [[ "$ep" == "wazuh-endpoints" ]]; then
    if ! grep -Eq 'endpoints|warnings' /tmp/cybersoc_ui_api.out; then
      warns=$((warns+1))
      log "WARN Wazuh status not visible"
    fi
  fi
done

if [[ -d dist ]] && command -v rg >/dev/null 2>&1; then
  if ! rg -n "Mission Control|SOC Operations|Integrations and Log Sources|Endpoint and Identity|Parser Quality|Detection Engineering|SOAR and Response|DR Resilience" dist -S >> "$LOG_FILE" 2>&1; then
    warns=$((warns+1))
    log "WARN expected major labels not found in dist"
  fi
fi

if command -v rg >/dev/null 2>&1 && rg -n "\[object Object\]|undefined" dist src -S >> "$LOG_FILE" 2>&1; then
  warns=$((warns+1))
  log "WARN potential [object Object]/undefined strings found"
fi

echo "final_ui_route=$BASE_URL/" >> "$SUMMARY_FILE"
echo "api_base=$API_BASE" >> "$SUMMARY_FILE"
echo "failures=$fails" >> "$SUMMARY_FILE"
echo "warnings=$warns" >> "$SUMMARY_FILE"
if [[ "$fails" -eq 0 ]]; then
  echo "status=pass-with-$warns-warnings" >> "$SUMMARY_FILE"
else
  echo "status=fail" >> "$SUMMARY_FILE"
fi

log "Summary written to $SUMMARY_FILE"
exit 0
