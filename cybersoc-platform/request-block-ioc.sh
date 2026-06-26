#!/usr/bin/env bash
set -e

IOC_VALUE="$1"
TARGET_CONTROL="${2:-firewall}"
REASON="${3:-IOC match observed in CyberSOC}"

if [ -z "$IOC_VALUE" ]; then
  echo "Usage: ./request-block-ioc.sh IOC_VALUE firewall|waf|edr reason"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into soc_blocklist_requests (
  id,
  ioc_id,
  indicator_type,
  indicator_value,
  requested_by,
  approval_status,
  block_status,
  target_control,
  reason,
  expiry_at,
  created_at,
  updated_at
)
select
  'BLOCK-' || md5(i.id || '-$TARGET_CONTROL'),
  i.id,
  i.indicator_type,
  i.indicator_value,
  'soc',
  'pending',
  'not_applied',
  '$TARGET_CONTROL',
  '$REASON',
  now() + interval '7 days',
  now(),
  now()
from soc_threat_iocs i
where i.indicator_value = '$IOC_VALUE'
limit 1
on conflict (id) do update set
  reason = excluded.reason,
  approval_status = 'pending',
  block_status = 'not_applied',
  target_control = excluded.target_control,
  expiry_at = excluded.expiry_at,
  updated_at = now();

select *
from soc_blocklist_requests
where indicator_value = '$IOC_VALUE'
order by created_at desc;
SQL
