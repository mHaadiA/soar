#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
insert into soc_asset_risk_register (
  id,
  asset_id,
  hostname,
  ip_address,
  asset_type,
  os_type,
  department,
  owner_name,
  business_service,
  internet_exposed,
  crown_jewel,
  criticality,
  environment,
  data_classification,
  last_seen,
  created_at,
  updated_at
)
select
  'ASSET-RISK-' || md5(coalesce(ip_address, hostname)),
  id,
  hostname,
  ip_address,
  case
    when endpoint_role like '%domain_controller%' then 'domain_controller'
    when endpoint_role like '%server%' then 'server'
    else coalesce(endpoint_role, 'endpoint')
  end,
  os_type,
  department,
  owner_name,
  endpoint_role,
  false,
  case
    when criticality = 'critical' then true
    else false
  end,
  criticality,
  'production',
  case
    when endpoint_role = 'domain_controller' then 'restricted'
    else 'internal'
  end,
  last_seen,
  now(),
  now()
from endpoint_inventory
where hostname is not null
on conflict (id) do update set
  asset_id = excluded.asset_id,
  hostname = excluded.hostname,
  ip_address = excluded.ip_address,
  asset_type = excluded.asset_type,
  os_type = excluded.os_type,
  department = excluded.department,
  owner_name = excluded.owner_name,
  business_service = excluded.business_service,
  crown_jewel = excluded.crown_jewel,
  criticality = excluded.criticality,
  last_seen = excluded.last_seen,
  updated_at = now();

select id, hostname, ip_address, asset_type, os_type, criticality, crown_jewel, internet_exposed
from soc_asset_risk_register
order by criticality, hostname;
SQL
