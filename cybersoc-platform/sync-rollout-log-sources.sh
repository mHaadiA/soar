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
insert into log_source_register (
  id,
  source_name,
  source_ip,
  source_type,
  owner_department,
  protocol,
  port,
  parser_status,
  onboarding_status,
  criticality,
  notes,
  created_at,
  updated_at
)
select
  'SRC-' || upper(replace(coalesce(source_ip, id), '.', '-')),
  item_name,
  source_ip,
  item_type,
  owner_team,
  coalesce(protocol, 'udp'),
  coalesce(port, 5514),
  case
    when validation_status = 'validated' then 'active'
    when validation_status = 'partial' then 'partial'
    else 'pending'
  end,
  case
    when acceptance_status = 'accepted' then 'onboarded'
    else onboarding_status
  end,
  criticality,
  coalesce(notes,'') || ' | Synced from Day 23 rollout item ' || id,
  now(),
  now()
from soc_rollout_items
where item_type in ('fortianalyzer','firewall','waf','syslog','application_log','database_log')
  and source_ip is not null
  and source_ip not like 'REPLACE%'
on conflict (id) do update set
  source_name = excluded.source_name,
  source_ip = excluded.source_ip,
  source_type = excluded.source_type,
  owner_department = excluded.owner_department,
  protocol = excluded.protocol,
  port = excluded.port,
  parser_status = excluded.parser_status,
  onboarding_status = excluded.onboarding_status,
  criticality = excluded.criticality,
  notes = excluded.notes,
  updated_at = now();

select id, source_name, source_ip, source_type, parser_status, onboarding_status, criticality
from log_source_register
order by criticality, source_name;
SQL
