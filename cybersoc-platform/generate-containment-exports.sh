#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

EXPORT_DIR="exports/containment/$(date +%F)"
mkdir -p "$EXPORT_DIR"

IP_FILE="$EXPORT_DIR/firewall-ip-blocklist.txt"
FORTIGATE_CLI="$EXPORT_DIR/fortigate-address-objects.txt"
DOMAIN_FILE="$EXPORT_DIR/domain-blocklist.txt"
URL_FILE="$EXPORT_DIR/url-blocklist.txt"
SUMMARY_FILE="$EXPORT_DIR/containment-summary.txt"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -At' <<'SQL' > "$IP_FILE"
select distinct indicator_value
from soc_soar_executions
where approval_status = 'approved'
  and execution_status in ('pending_export','exported')
  and indicator_type = 'ip'
  and indicator_value ~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'
order by indicator_value;
SQL

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -At' <<'SQL' > "$DOMAIN_FILE"
select distinct indicator_value
from soc_soar_executions
where approval_status = 'approved'
  and execution_status in ('pending_export','exported')
  and indicator_type = 'domain'
order by indicator_value;
SQL

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -At' <<'SQL' > "$URL_FILE"
select distinct indicator_value
from soc_soar_executions
where approval_status = 'approved'
  and execution_status in ('pending_export','exported')
  and indicator_type = 'url'
order by indicator_value;
SQL

{
  echo "config firewall address"
  while read -r ip; do
    [ -z "$ip" ] && continue
    safe_name=$(echo "$ip" | tr '.' '_')
    echo "    edit \"BLK_${safe_name}\""
    echo "        set subnet ${ip} 255.255.255.255"
    echo "        set comment \"CyberSOC SOAR block export $(date -Iseconds)\""
    echo "    next"
  done < "$IP_FILE"
  echo "end"
  echo
  echo "config firewall addrgrp"
  echo "    edit \"CyberSOC_Blocklist\""
  echo -n "        set member"
  while read -r ip; do
    [ -z "$ip" ] && continue
    safe_name=$(echo "$ip" | tr '.' '_')
    echo -n " \"BLK_${safe_name}\""
  done < "$IP_FILE"
  echo
  echo "    next"
  echo "end"
} > "$FORTIGATE_CLI"

IP_COUNT=$(grep -cve '^\s*$' "$IP_FILE" || true)
DOMAIN_COUNT=$(grep -cve '^\s*$' "$DOMAIN_FILE" || true)
URL_COUNT=$(grep -cve '^\s*$' "$URL_FILE" || true)

cat > "$SUMMARY_FILE" <<SUMMARY
CyberSOC SOAR Containment Export
Generated: $(date -Iseconds)

Files:
- Firewall IP blocklist: $IP_FILE
- FortiGate CLI address objects: $FORTIGATE_CLI
- Domain blocklist: $DOMAIN_FILE
- URL blocklist: $URL_FILE

Counts:
- IP indicators: $IP_COUNT
- Domain indicators: $DOMAIN_COUNT
- URL indicators: $URL_COUNT

Mode:
- Export-only
- Manual implementation required
- Validate against false positives before applying
SUMMARY

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_soar_executions
set
  execution_status = 'exported',
  output_file = '$EXPORT_DIR',
  executed_by = 'soar-engine',
  executed_at = now(),
  updated_at = now()
where approval_status = 'approved'
  and execution_status = 'pending_export';

insert into soc_containment_exports (
  id,
  export_type,
  target_control,
  export_file,
  total_indicators,
  generated_by,
  generated_at,
  status,
  notes
)
values
(
  'EXPORT-' || md5('$EXPORT_DIR-firewall'),
  'blocklist',
  'firewall',
  '$IP_FILE',
  $IP_COUNT,
  'soar-engine',
  now(),
  'generated',
  'Export-only firewall IP blocklist generated.'
),
(
  'EXPORT-' || md5('$EXPORT_DIR-domain'),
  'blocklist',
  'dns_waf',
  '$DOMAIN_FILE',
  $DOMAIN_COUNT,
  'soar-engine',
  now(),
  'generated',
  'Export-only domain blocklist generated.'
),
(
  'EXPORT-' || md5('$EXPORT_DIR-url'),
  'blocklist',
  'waf_proxy',
  '$URL_FILE',
  $URL_COUNT,
  'soar-engine',
  now(),
  'generated',
  'Export-only URL blocklist generated.'
)
on conflict (id) do nothing;

select * from soc_containment_exports
order by generated_at desc
limit 10;
SQL

echo "Generated containment exports in: $EXPORT_DIR"
cat "$SUMMARY_FILE"
