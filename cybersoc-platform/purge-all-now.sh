#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

echo "Purging all current threat_events, alerts, and closed/resolved incidents..."

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
create table if not exists threat_events_archive
as select * from threat_events where false;

create table if not exists alerts_archive
as select * from alerts where false;

insert into threat_events_archive
select *
from threat_events
on conflict do nothing;

insert into alerts_archive
select *
from alerts
on conflict do nothing;

delete from threat_events;
delete from alerts;

delete from incidents
where status in ('closed','resolved');

vacuum analyze threat_events;
vacuum analyze alerts;
vacuum analyze incidents;

select 'threat_events_remaining' as metric, count(*) from threat_events
union all
select 'threat_events_archive', count(*) from threat_events_archive
union all
select 'alerts_remaining', count(*) from alerts
union all
select 'alerts_archive', count(*) from alerts_archive
union all
select 'closed_or_resolved_incidents_remaining', count(*) from incidents where status in ('closed','resolved');
SQL

echo "Purge complete."
