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
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Archive old threat events (retain 24 hours)
insert into threat_events_archive
select *
from threat_events
where timestamp < now() - interval '24 hours'
on conflict do nothing;

delete from threat_events
where timestamp < now() - interval '24 hours';

-- Archive old alerts (retain 24 hours)
insert into alerts_archive
select *
from alerts
where created_at < now() - interval '24 hours'
on conflict do nothing;

delete from alerts
where created_at < now() - interval '24 hours'
  and status in ('closed','resolved','false_positive');

-- Keep incidents for 24 hours, but only delete closed/resolved
delete from incidents
where created_at < now() - interval '24 hours'
  and status in ('closed','resolved');

vacuum analyze threat_events;
vacuum analyze alerts;
vacuum analyze incidents;

select 'threat_events' as table_name, count(*) from threat_events
union all
select 'threat_events_archive', count(*) from threat_events_archive
union all
select 'alerts', count(*) from alerts
union all
select 'alerts_archive', count(*) from alerts_archive
union all
select 'incidents', count(*) from incidents;
SQL
