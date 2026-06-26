#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="/home/sajjad/cybersoc-platform"
OUT_DIR="$REPO_ROOT/reports/wazuh-console"

INDEXER_CONTAINER="${INDEXER_CONTAINER:-cybersoc-platform-wazuh-indexer-1}"
MANAGER_CONTAINER="${MANAGER_CONTAINER:-cybersoc-wazuh-manager-1}"
DASHBOARD_CONTAINER="${DASHBOARD_CONTAINER:-cybersoc-wazuh-dashboard-1}"
POSTGRES_CONTAINER_HINT="${POSTGRES_CONTAINER_HINT:-postgres}"

mkdir -p "$OUT_DIR"

MASK_FILTER_PY=$(cat <<'PY'
import re
import sys

text = sys.stdin.read()
patterns = [
    (r'((?:INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD|API_PASSWORD|WAZUH_API_PASSWORD|DASHBOARD_PASSWORD|PASSWORD|TOKEN|SECRET|KEY)\s*[:=]\s*["\']?)([^"\n\r\']+)(["\']?)', r'\1****\3'),
    (r'((?:opensearch\.password|password|passphrase)\s*:\s*["\']?)([^"\n\r\']+)(["\']?)', r'\1****\3'),
    (r'((?:username|run_as)\s*:\s*)(.+)', r'\1\2'),
    (r'([?&](?:password|token|key|secret)=)([^&\s]+)', r'\1****'),
    (r'\beyJ[a-zA-Z0-9_-]+\.[a-zA-Z0-9._-]+\.[a-zA-Z0-9._-]+\b', '****JWT****'),
]

for pattern, repl in patterns:
    text = re.sub(pattern, repl, text, flags=re.IGNORECASE)

sys.stdout.write(text)
PY
)

mask_stream() {
  python3 -c "$MASK_FILTER_PY"
}

mask_value() {
  local raw="${1:-}"
  python3 - "$raw" <<'PY'
import sys

value = sys.argv[1]
if not value:
    print("(missing)")
elif len(value) <= 4:
    print("****")
else:
    print(value[:2] + "****" + value[-2:])
PY
}

discover_setting() {
  local key="$1"
  shift
  python3 - "$key" "$@" <<'PY'
import pathlib
import re
import sys

key = sys.argv[1]
files = sys.argv[2:]

patterns = {
    "INDEXER_USERNAME": [
        re.compile(r'INDEXER_USERNAME\s*[:=]\s*["\']?([^"\s\']+)'),
        re.compile(r'opensearch\.username\s*:\s*["\']?([^"\s\']+)'),
    ],
    "INDEXER_PASSWORD": [
        re.compile(r'(?:INDEXER_PASSWORD|WAZUH_INDEXER_PASSWORD|OPENSEARCH_PASSWORD)\s*[:=]\s*["\']?([^"\s\']+)'),
        re.compile(r'opensearch\.password\s*:\s*["\']?([^"\s\']+)'),
    ],
    "API_USERNAME": [
        re.compile(r'(?:API_USERNAME|WAZUH_API_USERNAME)\s*[:=]\s*["\']?([^"\s\']+)'),
    ],
    "API_PASSWORD": [
        re.compile(r'(?:API_PASSWORD|WAZUH_API_PASSWORD)\s*[:=]\s*["\']?([^"\s\']+)'),
    ],
}

def load_text(path_str):
    path = pathlib.Path(path_str)
    try:
        return path.read_text()
    except Exception:
        return None

def search_wazuh_yaml(text, field):
    match = re.search(r'^\s*' + field + r'\s*:\s*["\']?([^"\n\r\']+)', text, flags=re.MULTILINE)
    return match.group(1).strip() if match else None

for file_name in files:
    text = load_text(file_name)
    if not text:
        continue

    if key in ("API_USERNAME", "API_PASSWORD") and pathlib.Path(file_name).name == "wazuh.yml":
        field = "username" if key == "API_USERNAME" else "password"
        value = search_wazuh_yaml(text, field)
        if value:
            print(value)
            print(file_name)
            sys.exit(0)

    for pattern in patterns[key]:
        match = pattern.search(text)
        if match:
            print(match.group(1).strip())
            print(file_name)
            sys.exit(0)

print("")
print("")
PY
}

discover_credentials() {
  local files=(
    "$REPO_ROOT/wazuh-dashboard-config/wazuh/wazuh.yml"
    "$REPO_ROOT/wazuh-dashboard-config/opensearch_dashboards.yml"
    "$REPO_ROOT/wazuh-dashboard/opensearch_dashboards.yml"
    "$REPO_ROOT/docker-compose.production.yml"
    "$REPO_ROOT/.env"
    "$REPO_ROOT/backend/.env"
  )

  local pair

  if [ -n "${INDEXER_USERNAME:-}" ]; then
    INDEXER_USERNAME_SOURCE="environment"
  else
    pair="$(discover_setting INDEXER_USERNAME "${files[@]}")"
    INDEXER_USERNAME="$(printf '%s' "$pair" | sed -n '1p')"
    INDEXER_USERNAME_SOURCE="$(printf '%s' "$pair" | sed -n '2p')"
  fi

  if [ -n "${INDEXER_PASSWORD:-}" ]; then
    INDEXER_PASSWORD_SOURCE="environment"
  else
    pair="$(discover_setting INDEXER_PASSWORD "${files[@]}")"
    INDEXER_PASSWORD="$(printf '%s' "$pair" | sed -n '1p')"
    INDEXER_PASSWORD_SOURCE="$(printf '%s' "$pair" | sed -n '2p')"
  fi

  if [ -n "${API_USERNAME:-}" ]; then
    API_USERNAME_SOURCE="environment"
  else
    pair="$(discover_setting API_USERNAME "${files[@]}")"
    API_USERNAME="$(printf '%s' "$pair" | sed -n '1p')"
    API_USERNAME_SOURCE="$(printf '%s' "$pair" | sed -n '2p')"
  fi

  if [ -n "${API_PASSWORD:-}" ]; then
    API_PASSWORD_SOURCE="environment"
  else
    pair="$(discover_setting API_PASSWORD "${files[@]}")"
    API_PASSWORD="$(printf '%s' "$pair" | sed -n '1p')"
    API_PASSWORD_SOURCE="$(printf '%s' "$pair" | sed -n '2p')"
  fi
}

print_credential_summary() {
  echo "Indexer username source: ${INDEXER_USERNAME_SOURCE:-unknown}"
  echo "Indexer username: ${INDEXER_USERNAME:-"(missing)"}"
  echo "Indexer password source: ${INDEXER_PASSWORD_SOURCE:-unknown}"
  echo "Indexer password: $(mask_value "${INDEXER_PASSWORD:-}")"
  echo "Wazuh API username source: ${API_USERNAME_SOURCE:-unknown}"
  echo "Wazuh API username: ${API_USERNAME:-"(missing)"}"
  echo "Wazuh API password source: ${API_PASSWORD_SOURCE:-unknown}"
  echo "Wazuh API password: $(mask_value "${API_PASSWORD:-}")"
}

require_command() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "ERROR: required command not found: $cmd"
    return 1
  fi
}

detect_networks() {
  INDEXER_NETWORKS="$(docker inspect "$INDEXER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null | sed '/^$/d' || true)"
  MANAGER_NETWORKS="$(docker inspect "$MANAGER_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null | sed '/^$/d' || true)"
  DASHBOARD_NETWORKS="$(docker inspect "$DASHBOARD_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null | sed '/^$/d' || true)"

  INDEXER_PRIMARY_NETWORK="$(printf '%s\n' "$INDEXER_NETWORKS" | head -n 1)"
  MANAGER_PRIMARY_NETWORK="$(printf '%s\n' "$MANAGER_NETWORKS" | head -n 1)"
}

collect_http_code() {
  local url="$1"
  local outfile="$2"
  shift 2
  curl -k -sS -o "$outfile" -w "%{http_code}" "$@" "$url" 2>/dev/null || true
}

contains_text() {
  local file="$1"
  local pattern="$2"
  grep -Eiq "$pattern" "$file" 2>/dev/null
}

first_postgres_container() {
  docker ps --format '{{.Names}}' 2>/dev/null | grep -E "${POSTGRES_CONTAINER_HINT}" | head -n 1 || true
}

write_summary_lines() {
  local summary_file="$1"
  shift
  : > "$summary_file"
  printf '%s\n' "$@" >> "$summary_file"
}

join_csv() {
  local IFS=,
  echo "$*"
}
