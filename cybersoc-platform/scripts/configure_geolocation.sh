#!/usr/bin/env bash
set -euo pipefail

TARGET="${GEOIP_MMDB:-/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb}"
SOURCE_FILE="${1:-}"
TMP_DIR="${TMPDIR:-/tmp}/cybersoc-geoip"

mkdir -p "$(dirname "$TARGET")"

if [[ -n "$SOURCE_FILE" ]]; then
  if [[ ! -f "$SOURCE_FILE" ]]; then
    echo "Source MMDB file not found: $SOURCE_FILE" >&2
    exit 1
  fi
  cp "$SOURCE_FILE" "$TARGET"
  chmod 0644 "$TARGET"
  echo "GeoIP database installed at $TARGET"
  echo "Set GEOIP_MMDB=$TARGET for the backend container."
  exit 0
fi

if [[ -z "${MAXMIND_LICENSE_KEY:-}" ]]; then
  cat <<MSG
GeoIP database is not installed.

Provide an existing GeoLite2-City.mmdb:
  scripts/configure_geolocation.sh /path/to/GeoLite2-City.mmdb

Or set MAXMIND_LICENSE_KEY to download GeoLite2 City under MaxMind's license:
  MAXMIND_LICENSE_KEY=... scripts/configure_geolocation.sh

Backend env:
  GEOIP_MMDB=$TARGET
MSG
  exit 0
fi

command -v curl >/dev/null 2>&1 || { echo "curl is required for MaxMind download" >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo "tar is required for MaxMind download" >&2; exit 1; }

rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"
curl -fsSL \
  "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-City&license_key=${MAXMIND_LICENSE_KEY}&suffix=tar.gz" \
  -o "$TMP_DIR/GeoLite2-City.tar.gz"
tar -xzf "$TMP_DIR/GeoLite2-City.tar.gz" -C "$TMP_DIR"
MMDB="$(find "$TMP_DIR" -name GeoLite2-City.mmdb -type f | head -n 1)"
if [[ -z "$MMDB" ]]; then
  echo "Downloaded archive did not contain GeoLite2-City.mmdb" >&2
  exit 1
fi
cp "$MMDB" "$TARGET"
chmod 0644 "$TARGET"
echo "GeoIP database installed at $TARGET"
echo "Set GEOIP_MMDB=$TARGET for the backend container and restart backend."
