#!/usr/bin/env bash
set -e

SHIFT_NAME="${1:-Daily Operations}"
ANALYST_NAME="${2:-SOC Analyst}"

cd /home/sajjad/cybersoc-platform

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_SHIFT=$(sql_escape "$SHIFT_NAME")
SAFE_ANALYST=$(sql_escape "$ANALYST_NAME")

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into soc_daily_operations_log (
  id,
  operation_date,
  shift_name,
  analyst_name,
  health_status,
  ingestion_status,
  alert_review_status,
  incident_review_status,
  vuln_review_status,
  ti_review_status,
  soar_review_status,
  tuning_review_status,
  summary,
  next_actions,
  created_at,
  updated_at
)
select
  'OPS-' || to_char(current_date, 'YYYYMMDD') || '-' || md5('$SAFE_SHIFT'),
  current_date,
  '$SAFE_SHIFT',
  '$SAFE_ANALYST',
  case when (select count(*) from vw_day20_final_operations_score) > 0 then 'reviewed' else 'pending' end,
  case when (select count(*) from vw_log_source_ingestion_health where ingestion_status = 'active') > 0 then 'active_sources_present' else 'no_active_sources' end,
  case when (select count(*) from alerts where created_at > now() - interval '24 hours') >= 0 then 'review_required' else 'no_alerts' end,
  case when (select count(*) from incidents where status not in ('closed','resolved')) > 0 then 'open_incidents_exist' else 'no_open_incidents' end,
  case when (select count(*) from soc_vulnerability_findings where status = 'open' and severity = 'critical') > 0 then 'critical_vulns_exist' else 'no_critical_vulns' end,
  case when (select count(*) from soc_ioc_matches where matched_at > now() - interval '24 hours') > 0 then 'ioc_matches_exist' else 'no_recent_ioc_matches' end,
  case when (select count(*) from soc_soar_recommendations where status = 'pending_review') > 0 then 'pending_soar_review' else 'no_pending_soar' end,
  case when (select count(*) from soc_alert_tuning_candidates where status = 'pending_review') > 0 then 'pending_tuning_review' else 'no_pending_tuning' end,
  'Daily operations log generated automatically.',
  'Review dashboards, investigate high-risk queues, collect evidence, and update shift handover.',
  now(),
  now()
on conflict (id) do update set
  analyst_name = excluded.analyst_name,
  health_status = excluded.health_status,
  ingestion_status = excluded.ingestion_status,
  alert_review_status = excluded.alert_review_status,
  incident_review_status = excluded.incident_review_status,
  vuln_review_status = excluded.vuln_review_status,
  ti_review_status = excluded.ti_review_status,
  soar_review_status = excluded.soar_review_status,
  tuning_review_status = excluded.tuning_review_status,
  summary = excluded.summary,
  next_actions = excluded.next_actions,
  updated_at = now();

select *
from soc_daily_operations_log
where operation_date = current_date
order by updated_at desc;
SQL
