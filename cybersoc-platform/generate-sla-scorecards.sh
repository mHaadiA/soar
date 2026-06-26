#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

CYCLE_ID="${1:-EXEC-REVIEW-$(date +%Y%m)}"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_sla_scorecards (
  id,
  review_cycle_id,
  sla_area,
  total_items,
  within_sla,
  due_soon,
  breached,
  closed_items,
  sla_attainment_percent,
  risk_status,
  owner_team,
  executive_summary,
  created_at,
  updated_at
)
select
  '$CYCLE_ID-SLA-' || upper(replace(sla_area, ' ', '-')),
  '$CYCLE_ID',
  sla_area,
  count(*),
  count(*) filter (where sla_status = 'within_sla'),
  count(*) filter (where sla_status = 'due_soon'),
  count(*) filter (where sla_status = 'breached'),
  count(*) filter (where sla_status = 'closed'),
  round(
    (
      count(*) filter (where sla_status in ('within_sla','closed'))::numeric
      / nullif(count(*), 0)
    ) * 100,
    2
  ),
  case
    when count(*) filter (where sla_status = 'breached') > 0 then 'attention'
    when count(*) filter (where sla_status = 'due_soon') > 0 then 'watch'
    else 'normal'
  end,
  case
    when sla_area = 'incident' then 'SOC Manager'
    when sla_area = 'vulnerability_remediation' then 'Vulnerability Management'
    when sla_area = 'alert_tuning' then 'Detection Engineering'
    else 'SOC'
  end,
  'SLA scorecard generated from SOC SLA monitoring queue.',
  now(),
  now()
from soc_sla_monitoring
group by sla_area
on conflict (id) do update set
  total_items = excluded.total_items,
  within_sla = excluded.within_sla,
  due_soon = excluded.due_soon,
  breached = excluded.breached,
  closed_items = excluded.closed_items,
  sla_attainment_percent = excluded.sla_attainment_percent,
  risk_status = excluded.risk_status,
  owner_team = excluded.owner_team,
  executive_summary = excluded.executive_summary,
  updated_at = now();

select
  sla_area,
  total_items,
  within_sla,
  due_soon,
  breached,
  closed_items,
  sla_attainment_percent,
  risk_status,
  owner_team
from soc_sla_scorecards
where review_cycle_id = '$CYCLE_ID'
order by risk_status, sla_area;
SQL
