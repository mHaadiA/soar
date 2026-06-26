#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-live-dashboard"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/rollback-wazuh-live-dashboard-latest.log"
exec > >(tee "$LOG") 2>&1

LATEST_BACKUP="$(find backups -maxdepth 1 -type d -name 'wazuh-live-dashboard-*' | sort | tail -n 1 || true)"
PRE_EDIT_BACKUP="backups/wazuh-live-dashboard-ui-pre-2026-06-02"

restore_file() {
  local backup_root="$1"
  local file="$2"

  for candidate in \
    "$backup_root/$file" \
    "$backup_root/$(basename "$file")" \
    "$backup_root/$(basename "$file").bak"
  do
    if [ -f "$candidate" ]; then
      cp "$candidate" "$file"
      echo "Restored $file from $candidate"
      return 0
    fi
  done

  return 1
}

docker_api_call() {
  python3 - "$1" "$2" <<'PY'
import socket
import sys

method = sys.argv[1]
path = sys.argv[2]

sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
sock.connect('/var/run/docker.sock')
req = f"{method} {path} HTTP/1.1\r\nHost: localhost\r\nContent-Length: 0\r\n\r\n".encode()
sock.sendall(req)
data = b''
while True:
    chunk = sock.recv(65536)
    if not chunk:
        break
    data += chunk
sock.close()
status_line = data.split(b'\r\n', 1)[0].decode(errors='ignore')
print(status_line)
if ' 2' not in status_line and ' 3' not in status_line and ' 404 ' not in status_line:
    sys.exit(1)
PY
}

remove_container() {
  local name="$1"
  if command -v docker >/dev/null 2>&1; then
    docker rm -f "$name" 2>/dev/null || true
  else
    docker_api_call DELETE "/containers/${name}?force=true" || true
  fi
}

restart_container() {
  local name="$1"
  if command -v docker >/dev/null 2>&1; then
    docker restart "$name" >/dev/null
  else
    docker_api_call POST "/containers/${name}/restart"
  fi
}

echo "============================================================"
echo "Rollback Wazuh Live Dashboard"
echo "============================================================"

echo
echo "=== 1. Stop live bridge container ==="
remove_container "cybersoc-wazuh-live-api"

echo
echo "=== 2. Restore latest known UI/API files if backups exist ==="
RESTORED=0

for ROOT in "$LATEST_BACKUP" "$PRE_EDIT_BACKUP"; do
  [ -n "${ROOT:-}" ] || continue
  [ -d "$ROOT" ] || continue

  restore_file "$ROOT" "wazuh-live-api/server.js" && RESTORED=1 || true
  restore_file "$ROOT" "docker-compose.wazuh-live-api.yml" && RESTORED=1 || true
  restore_file "$ROOT" "siem-soar-wazuh-ui/app.js" && RESTORED=1 || true
  restore_file "$ROOT" "siem-soar-wazuh-ui/nginx-standalone.conf" && RESTORED=1 || true
  restore_file "$ROOT" "siem-soar-wazuh-ui/styles.css" && RESTORED=1 || true
  restore_file "$ROOT" "verify-wazuh-live-dashboard.sh" && RESTORED=1 || true

  if [ "$RESTORED" -eq 1 ]; then
    break
  fi
done

if [ "$RESTORED" -eq 1 ]; then
  echo "Rollback files restored."
else
  echo "No prior backup files found. Live API container was removed, but UI files were left unchanged."
fi

echo
echo "=== 3. Recreate or restart UI container ==="
if command -v docker >/dev/null 2>&1; then
  docker compose -f docker-compose.siem-soar-wazuh-ui.yml up -d
else
  restart_container "cybersoc-siem-soar-wazuh-ui"
fi

echo
echo "=== 4. Optionally recreate live API if rollback backup included it ==="
if [ "$RESTORED" -eq 1 ] && grep -q 'cybersoc-wazuh-live-api' docker-compose.wazuh-live-api.yml 2>/dev/null; then
  if command -v docker >/dev/null 2>&1; then
    docker compose -f docker-compose.wazuh-live-api.yml up -d || true
  else
    echo "Docker CLI not present; live API recreation requires a pre-existing container definition."
  fi
fi

echo
echo "============================================================"
echo "Rollback complete."
echo "Existing CyberSOC UI on 443 and Wazuh Dashboard on 5601 were not touched."
echo "Log saved to: $LOG"
echo "============================================================"
