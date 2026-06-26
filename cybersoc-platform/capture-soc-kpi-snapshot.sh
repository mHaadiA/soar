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
insert into soc_kpi_history (
  id,
  snapshot_date,
  snapshot_time,
  events_24h,
  alerts_24h,
  critical_alerts_24h,
  high_alerts_24h,
  open_incidents,
  sla_breached_incidents,
  connected_integrations,
  active_log_sources,
  stale_log_sources,
  open_vulnerabilities,
  critical_vulnerabilities,
  overdue_remediation_tasks,
  active_iocs,
  ioc_matches_24h,
  soar_pending_review,
  tuning_pending_review,
  soc_maturity_score
)
select
  'KPI-' || to_char(now(), 'YYYYMMDD-HH24MI'),
  current_date,
  now(),
  coalesce((select count(*) from threat_events where timestamp > now() - interval '24 hours'), 0),
  coalesce((select count(*) from alerts where created_at > now() - interval '24 hours'), 0),
  coalesce((select count(*) from alerts where severity = 'critical' and created_at > now() - interval '24 hours'), 0),
  coalesce((select count(*) from alerts where severity = 'high' and created_at > now() - interval '24 hours'), 0),
  coalesce((select count(*) from incidents where status not in ('closed','resolved')), 0),
  coalesce((select count(*) from incidents where sla_due_at < now() and status not in ('closed','resolved')), 0),
  coalesce((select count(*) from integrations where status = 'connected'), 0),
  coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status = 'active'), 0),
  coalesce((select count(*) from vw_log_source_ingestion_health where ingestion_status in ('stale','no_events')), 0),
  coalesce((select count(*) from soc_vulnerability_findings where status = 'open'), 0),
  coalesce((select count(*) from soc_vulnerability_findings where status = 'open' and severity = 'critical'), 0),
  coalesce((select count(*) from soc_remediation_tasks where status = 'open' and due_date < current_date), 0),
  coalesce((select count(*) from soc_threat_iocs where status = 'active'), 0),
  coalesce((select count(*) from soc_ioc_matches where matched_at > now() - interval '24 hours'), 0),
  coalesce((select count(*) from soc_soar_recommendations where status = 'pending_review'), 0),
  coalesce((select count(*) from soc_alert_tuning_candidates where status = 'pending_review'), 0),
  coalesce((select round(avg(current_score)::numeric, 2) from soc_maturity_assessments where status = 'active'), 0)
on conflict (id) do nothing;

select *
from soc_kpi_history
order by snapshot_time desc
limit 5;
SQL
