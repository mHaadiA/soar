#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Parser Hardening Findings"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Sources with events but low parser coverage.
insert into soc_parser_hardening_findings (
  id,
  finding_area,
  finding_title,
  source_type,
  source_ip,
  parser_name,
  severity,
  finding_status,
  evidence,
  recommendation,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'PHF-LOW-PARSE-' || md5(coalesce(source,'unknown') || '-' || coalesce(normalized_source_type,'unknown')),
  'parser_coverage',
  'Low parser coverage for source ' || coalesce(source,'unknown'),
  normalized_source_type,
  source,
  parser_name,
  case when count(*) >= 1000 then 'high' else 'medium' end,
  'open',
  'Events 24h=' || count(*) || ', parsed=' || count(*) filter (where parser_name is not null),
  'Improve parser mapping or confirm source taxonomy for this log source.',
  'Detection Engineering',
  current_date + 14,
  now(),
  now()
from threat_events
where timestamp > now() - interval '24 hours'
group by source, normalized_source_type, parser_name
having count(*) > 0
   and count(*) filter (where parser_name is not null)::numeric / nullif(count(*),0) < 0.50
on conflict (id) do update set
  evidence = excluded.evidence,
  severity = excluded.severity,
  recommendation = excluded.recommendation,
  finding_status = 'open',
  updated_at = now();

-- Events with source type but missing critical IP/action fields.
insert into soc_parser_hardening_findings (
  id,
  finding_area,
  finding_title,
  source_type,
  source_ip,
  parser_name,
  severity,
  finding_status,
  evidence,
  recommendation,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'PHF-MISSING-FIELDS-' || md5(coalesce(source,'unknown') || '-' || coalesce(normalized_source_type,'unknown')),
  'field_coverage',
  'Missing normalized fields for source ' || coalesce(source,'unknown'),
  normalized_source_type,
  source,
  parser_name,
  'medium',
  'open',
  'Events 24h=' || count(*) ||
  ', missing_src_ip=' || count(*) filter (where src_ip is null) ||
  ', missing_dst_ip=' || count(*) filter (where dst_ip is null) ||
  ', missing_action=' || count(*) filter (where event_action is null),
  'Enhance parser extraction for src_ip, dst_ip, and event_action where applicable.',
  'Detection Engineering',
  current_date + 14,
  now(),
  now()
from threat_events
where timestamp > now() - interval '24 hours'
  and normalized_source_type in ('firewall','waf','active_directory','linux','application')
group by source, normalized_source_type, parser_name
having count(*) filter (where src_ip is null) > 0
    or count(*) filter (where event_action is null) > 0
on conflict (id) do update set
  evidence = excluded.evidence,
  recommendation = excluded.recommendation,
  finding_status = 'open',
  updated_at = now();

-- Unmapped source types.
insert into soc_parser_hardening_findings (
  id,
  finding_area,
  finding_title,
  source_type,
  source_ip,
  parser_name,
  severity,
  finding_status,
  evidence,
  recommendation,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'PHF-UNMAPPED-' || md5(coalesce(source,'unknown')),
  'source_normalization',
  'Unmapped source type for source ' || coalesce(source,'unknown'),
  normalized_source_type,
  source,
  parser_name,
  'medium',
  'open',
  'Events 24h=' || count(*) || ', normalized_source_type is empty or unknown.',
  'Add log_source_register entry or source normalization rule.',
  'Detection Engineering',
  current_date + 14,
  now(),
  now()
from threat_events
where timestamp > now() - interval '24 hours'
  and (normalized_source_type is null or normalized_source_type = '')
group by source, normalized_source_type, parser_name
on conflict (id) do update set
  evidence = excluded.evidence,
  recommendation = excluded.recommendation,
  finding_status = 'open',
  updated_at = now();

select
  finding_area,
  severity,
  finding_status,
  count(*) as findings
from soc_parser_hardening_findings
group by finding_area, severity, finding_status
order by finding_area, severity;
SQL
