#!/usr/bin/env bash
set -euo pipefail

MANAGER_CONTAINER="${MANAGER_CONTAINER:-cybersoc-wazuh-manager-1}"
EXTERNAL_SYSLOG_PORT="${EXTERNAL_SYSLOG_PORT:-514}"
ALLOWED_SYSLOG_SOURCES="${ALLOWED_SYSLOG_SOURCES:-10.61.3.21,10.50.246.189,10.50.30.202}"

if [ "$(id -u)" -ne 0 ]; then
  exec sudo "$0" "$@"
fi

MANAGER_IP="$(
  docker inspect "$MANAGER_CONTAINER" \
    --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' \
  | head -n 1
)"

if [ -z "$MANAGER_IP" ]; then
  echo "ERROR: Could not detect Wazuh manager container IP for $MANAGER_CONTAINER." >&2
  exit 1
fi

if systemctl list-unit-files cybersoc-wazuh-syslog-514.service >/dev/null 2>&1; then
  systemctl stop cybersoc-wazuh-syslog-514.service >/dev/null 2>&1 || true
  systemctl disable cybersoc-wazuh-syslog-514.service >/dev/null 2>&1 || true
  systemctl reset-failed cybersoc-wazuh-syslog-514.service >/dev/null 2>&1 || true
fi

delete_matching_rules() {
  local table="$1"
  local chain="$2"
  local source="$3"

  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    # Convert "-A CHAIN ..." output from iptables-save style listing to delete form.
    rule="${rule/#-A $chain/-D $chain}"
    if [ -n "$table" ]; then
      iptables -t "$table" $rule >/dev/null 2>&1 || true
    else
      iptables $rule >/dev/null 2>&1 || true
    fi
  done < <(
    if [ -n "$table" ]; then
      iptables -t "$table" -S "$chain"
    else
      iptables -S "$chain"
    fi \
      | grep -- "-s $source/32" \
      | grep -- "-p udp" \
      | grep -- "--dport $EXTERNAL_SYSLOG_PORT" \
      | grep -E -- "DNAT|ACCEPT" || true
  )
}

delete_drop_rules() {
  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    rule="${rule/#-A DOCKER-USER/-D DOCKER-USER}"
    iptables $rule >/dev/null 2>&1 || true
  done < <(
    iptables -S DOCKER-USER \
      | grep -- "-d $MANAGER_IP/32" \
      | grep -- "-p udp" \
      | grep -- "--dport $EXTERNAL_SYSLOG_PORT" \
      | grep -- "-j DROP" || true
  )
}

delete_drop_rules

IFS=',' read -r -a sources <<< "$ALLOWED_SYSLOG_SOURCES"
for raw_source in "${sources[@]}"; do
  source_ip="$(echo "$raw_source" | xargs)"
  [ -n "$source_ip" ] || continue

  delete_matching_rules nat PREROUTING "$source_ip"
  delete_matching_rules "" DOCKER-USER "$source_ip"

  iptables -t nat -I PREROUTING 1 \
    -p udp -s "$source_ip" --dport "$EXTERNAL_SYSLOG_PORT" \
    -j DNAT --to-destination "$MANAGER_IP:514"

  iptables -I DOCKER-USER 1 \
    -p udp -s "$source_ip" -d "$MANAGER_IP" --dport 514 \
    -j ACCEPT
done

iptables -A DOCKER-USER \
  -p udp -d "$MANAGER_IP" --dport 514 \
  -j DROP

echo "Applied Wazuh syslog DNAT to $MANAGER_IP:514 for: $ALLOWED_SYSLOG_SOURCES"
