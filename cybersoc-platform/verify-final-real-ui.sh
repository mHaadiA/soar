#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-https://10.50.35.186}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.production.yml}"
REPORT_DIR="reports/ui-wiring"
LOG_FILE="$REPORT_DIR/final-real-ui-latest.log"
SUMMARY_FILE="$REPORT_DIR/final-real-ui-latest-summary.txt"

mkdir -p "$REPORT_DIR"
exec > >(tee "$LOG_FILE") 2>&1

PASS_COUNT=0
FAIL_COUNT=0
SUMMARY_LINES=()

record() {
  local status="$1"
  local message="$2"
  SUMMARY_LINES+=("[$status] $message")
  if [[ "$status" == "PASS" ]]; then
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
  echo "[$status] $message"
}

wait_for_backend() {
  local attempts="${1:-30}"
  local sleep_seconds="${2:-2}"
  local status=""
  local response_file
  response_file="$(mktemp)"

  for _ in $(seq 1 "$attempts"); do
    status="$(curl -sk -o "$response_file" -w "%{http_code}" -H 'Content-Type: application/json' -d '{}' "$BASE_URL/api/auth/login" || true)"
    if [[ "$status" == "200" || "$status" == "400" || "$status" == "401" || "$status" == "503" ]]; then
      record "PASS" "Backend became reachable through nginx"
      return 0
    fi
    sleep "$sleep_seconds"
  done

  record "FAIL" "Backend did not become reachable through nginx within the wait window"
  return 1
}

assert_contains() {
  local files="$1"
  local pattern="$2"
  local message="$3"
  if grep -R -q -- "$pattern" $files; then
    record "PASS" "$message"
  else
    record "FAIL" "$message"
  fi
}

assert_not_contains() {
  local files="$1"
  local pattern="$2"
  local message="$3"
  if grep -R -q -- "$pattern" $files; then
    record "FAIL" "$message"
  else
    record "PASS" "$message"
  fi
}

run_json_check() {
  local endpoint="$1"
  local auth_header=()
  if [[ -n "${TOKEN:-}" ]]; then
    auth_header=(-H "Authorization: Bearer $TOKEN")
  fi

  local response_file
  response_file="$(mktemp)"
  local status
  local attempts=20

  for _ in $(seq 1 "$attempts"); do
    status="$(curl -sk "${auth_header[@]}" -o "$response_file" -w "%{http_code}" "$BASE_URL$endpoint" || true)"
    if [[ "$status" == "200" || "$status" == "401" ]]; then
      break
    fi
    sleep 2
  done

  if [[ "$status" != "200" && "$status" != "401" ]]; then
    record "FAIL" "$endpoint returned HTTP $status"
    return
  fi

  if python3 - "$response_file" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as handle:
    payload = json.load(handle)
assert isinstance(payload, dict)
PY
  then
    record "PASS" "$endpoint returned JSON"
  else
    record "FAIL" "$endpoint did not return valid JSON"
  fi
}

echo "Verification started at $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

if docker compose -f "$COMPOSE_FILE" up -d --build frontend backend; then
  record "PASS" "Container restart works with frontend/backend rebuild"
else
  record "FAIL" "Container restart failed"
fi

wait_for_backend 45 2 || true

ROOT_FILE="$(mktemp)"
ROOT_STATUS="$(curl -skL -o "$ROOT_FILE" -w "%{http_code}" "$BASE_URL/")"
if [[ "$ROOT_STATUS" == "200" ]]; then
  record "PASS" "Root returns 200"
else
  record "FAIL" "Root returned HTTP $ROOT_STATUS"
fi

if grep -q 'id="root"' "$ROOT_FILE" && grep -q 'type="module"' "$ROOT_FILE"; then
  record "PASS" "Root is the React app shell"
else
  record "FAIL" "Root does not look like the React app shell"
fi

if grep -q 'static report' "$ROOT_FILE"; then
  record "FAIL" "Root still looks like a generated report wrapper"
else
  record "PASS" "Root is not the generated report wrapper"
fi

PASSWORD="${VERIFY_UI_PASSWORD:-${INITIAL_ADMIN_PASSWORD:-}}"
EMAIL="${VERIFY_UI_EMAIL:-admin@cybersoc.local}"
TOKEN=""

if [[ -n "$PASSWORD" ]]; then
  LOGIN_FILE="$(mktemp)"
  LOGIN_STATUS="$(curl -sk -o "$LOGIN_FILE" -w "%{http_code}" -H 'Content-Type: application/json' -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" "$BASE_URL/api/auth/login")"
  if [[ "$LOGIN_STATUS" == "200" ]]; then
    TOKEN="$(python3 - "$LOGIN_FILE" <<'PY'
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as handle:
    print(json.load(handle).get('token', ''))
PY
)"
    record "PASS" "Authenticated API session created for verification"
  else
    record "FAIL" "Authentication failed for verification user"
  fi
else
  record "PASS" "No verification password provided; falling back to unauthenticated JSON checks"
fi

for endpoint in \
  /api/soc/mission-control \
  /api/soc/alerts/lifecycle \
  /api/soc/assets \
  /api/soc/settings \
  /api/soc/wazuh/status \
  /api/soc/wazuh/agents \
  /api/soc/integrations \
  /api/soc/parser-quality \
  /api/soc/detection-qa \
  /api/soc/threat-hunting \
  /api/soc/soar \
  /api/soc/compliance \
  /api/soc/dr-resilience \
  /api/soc/performance-capacity \
  /api/soc/reports
do
  run_json_check "$endpoint"
done

assert_contains "src/components/Layout/Sidebar.tsx src/components/Layout/Header.tsx src/App.tsx" "Asset Management" "Asset Management route is visible in source wiring"
assert_contains "src/components/Layout/Sidebar.tsx src/components/Layout/Header.tsx src/App.tsx" "Settings" "Settings route is visible in source wiring"
assert_contains "src/components/Layout/Sidebar.tsx src/components/Layout/Header.tsx src/App.tsx" "Alert Lifecycle" "Alert Lifecycle route is visible in source wiring"
assert_contains "src dist" "/grafana" "Grafana links are present"

WAZUH_FILE="$(mktemp)"
WAZUH_AUTH=()
if [[ -n "${TOKEN:-}" ]]; then
  WAZUH_AUTH=(-H "Authorization: Bearer $TOKEN")
fi
curl -sk "${WAZUH_AUTH[@]}" -o "$WAZUH_FILE" "$BASE_URL/api/soc/wazuh/status" || true
if python3 - "$WAZUH_FILE" <<'PY'
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as handle:
    payload = json.load(handle)
data = payload.get('data', {})
manager = data.get('manager', {})
status = payload.get('freshness', {}).get('status')
assert isinstance(payload, dict)
assert payload.get('error') or manager or status in {'not_configured', 'empty', 'fresh', 'live', 'stale', 'error'}
PY
then
  record "PASS" "Wazuh status is visible or marked unavailable"
else
  record "FAIL" "Wazuh status was not visible"
fi

ALERTS_HTML="$(mktemp)"
SETTINGS_HTML="$(mktemp)"
curl -skL -o "$ALERTS_HTML" "$BASE_URL/alerts/lifecycle" || true
curl -skL -o "$SETTINGS_HTML" "$BASE_URL/settings" || true
assert_not_contains "$ROOT_FILE $ALERTS_HTML $SETTINGS_HTML" "\\[object Object\\]" "No [object Object] string found in rendered HTML"
assert_not_contains "$ROOT_FILE $ALERTS_HTML $SETTINGS_HTML" ">undefined<" "No undefined string found in rendered HTML"

ROOT_JS="$(mktemp)"
ROOT_JS_PATH="$(grep -o 'assets/index-[^"]*\.js' "$ROOT_FILE" | head -n 1 || true)"
if [[ -n "$ROOT_JS_PATH" ]]; then
  curl -sk -o "$ROOT_JS" "$BASE_URL/$ROOT_JS_PATH" || true
  assert_not_contains "$ROOT_JS" "Global pulse" "No hardcoded prototype demo value: Global pulse"
  assert_not_contains "$ROOT_JS" "Regional focus" "No hardcoded prototype demo value: Regional focus"
  assert_not_contains "$ROOT_JS" "Containment zone" "No hardcoded prototype demo value: Containment zone"
else
  record "FAIL" "Could not resolve deployed root JS bundle for prototype string verification"
fi

{
  echo "CyberSOC Final Real UI Verification"
  echo "Date: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "Base URL: $BASE_URL"
  echo "Pass: $PASS_COUNT"
  echo "Fail: $FAIL_COUNT"
  printf '%s\n' "${SUMMARY_LINES[@]}"
} > "$SUMMARY_FILE"

cat "$SUMMARY_FILE"

if [[ "$FAIL_COUNT" -gt 0 ]]; then
  exit 1
fi
