#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${CYBERSOC_VERSION:-1.0.0}"
STAMP="$(date +%Y%m%d%H%M%S)"
PACKAGE_NAME="cybersoc-platform-installer-${VERSION}-${STAMP}.tar.gz"
PACKAGE_PATH="${ROOT_DIR}/${PACKAGE_NAME}"
TMP_PACKAGE="/tmp/${PACKAGE_NAME}"

NODE20_BIN="${HOME}/.local/node20/bin"
if [[ -x "${NODE20_BIN}/node" ]]; then
  export PATH="${NODE20_BIN}:${PATH}"
fi
export BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true
export BROWSERSLIST_IGNORE_OLD_DATA=true

cd "$ROOT_DIR"

echo "[INFO] Building frontend assets"
npm run build

echo "[INFO] Creating installer archive: ${PACKAGE_NAME}"
tar \
  --exclude='./.env' \
  --exclude='./node_modules' \
  --exclude='./backend/node_modules' \
  --exclude='./backend/logs' \
  --exclude='./backend/uploads' \
  --exclude='./backend/temp' \
  --exclude='./wazuh-certs' \
  --exclude='./*.tar.gz' \
  --exclude='./.git' \
  --exclude='./.cache' \
  -czf "$TMP_PACKAGE" \
  .

mv "$TMP_PACKAGE" "$PACKAGE_PATH"
echo "[SUCCESS] Package created: ${PACKAGE_PATH}"
echo "[INFO] Install on a VM with: tar -xzf ${PACKAGE_NAME} && sudo ./deploy.sh"
