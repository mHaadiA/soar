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
delete from soc_mitre_coverage;

insert into soc_mitre_coverage (
  id,
  mitre_tactic,
  mitre_technique,
  rule_count,
  alert_count_24h,
  alert_count_7d,
  last_alert_at,
  coverage_status,
  updated_at
)
select
  'MITRE-' || md5(coalesce(mitre_tactic,'unknown') || '-' || coalesce(mitre_technique,'unknown')),
  coalesce(mitre_tactic, 'Unmapped'),
  coalesce(mitre_technique, 'Unmapped'),
  count(distinct rule_id) filter (where rule_id is not null and rule_id <> ''),
  count(*) filter (where created_at > now() - interval '24 hours'),
  count(*) filter (where created_at > now() - interval '7 days'),
  max(created_at),
  case
    when coalesce(mitre_tactic,'') = '' or coalesce(mitre_technique,'') = '' then 'unmapped'
    when count(*) filter (where created_at > now() - interval '7 days') > 0 then 'active'
    else 'mapped_no_recent_alerts'
  end,
  now()
from alerts
group by coalesce(mitre_tactic, 'Unmapped'), coalesce(mitre_technique, 'Unmapped');

insert into soc_mitre_coverage (
  id,
  mitre_tactic,
  mitre_technique,
  rule_count,
  alert_count_24h,
  alert_count_7d,
  last_alert_at,
  coverage_status,
  updated_at
)
select
  'MITRE-TESTCASE-' || md5(coalesce(mitre_tactic,'unknown') || '-' || coalesce(mitre_technique,'unknown')),
  coalesce(mitre_tactic, 'Unmapped'),
  coalesce(mitre_technique, 'Unmapped'),
  count(distinct rule_id),
  0,
  0,
  null,
  'testcase_mapped',
  now()
from soc_detection_test_cases
where enabled = true
  and not exists (
    select 1
    from soc_mitre_coverage m
    where m.mitre_tactic = coalesce(soc_detection_test_cases.mitre_tactic, 'Unmapped')
      and m.mitre_technique = coalesce(soc_detection_test_cases.mitre_technique, 'Unmapped')
  )
group by coalesce(mitre_tactic, 'Unmapped'), coalesce(mitre_technique, 'Unmapped');

select
  mitre_tactic,
  mitre_technique,
  rule_count,
  alert_count_24h,
  alert_count_7d,
  last_alert_at,
  coverage_status
from soc_mitre_coverage
order by coverage_status, mitre_tactic, mitre_technique;
SQL
