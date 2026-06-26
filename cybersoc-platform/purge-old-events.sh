#!/usr/bin/env bash
set -e

RETENTION_HOURS="${1:-24}"
BATCH_SIZE="${2:-50000}"

cd /home/sajjad/cybersoc-platform

echo "Purging threat_events older than ${RETENTION_HOURS} hours in batches of ${BATCH_SIZE}"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
create table if not exists threat_events_archive
as select * from threat_events where false;

insert into threat_events_archive
select *
from threat_events
where timestamp < now() - interval '${RETENTION_HOURS} hours'
on conflict do nothing;

do \$\$
declare
  deleted_count integer := 1;
  total_deleted bigint := 0;
begin
  while deleted_count > 0 loop
    with old_rows as (
      select ctid
      from threat_events
      where timestamp < now() - interval '${RETENTION_HOURS} hours'
      limit ${BATCH_SIZE}
    )
    delete from threat_events t
    using old_rows o
    where t.ctid = o.ctid;

    get diagnostics deleted_count = row_count;
    total_deleted := total_deleted + deleted_count;

    raise notice 'Deleted batch: %, total deleted: %', deleted_count, total_deleted;

    perform pg_sleep(0.2);
  end loop;
end
\$\$;

vacuum analyze threat_events;

select 'threat_events_remaining' as metric, count(*) from threat_events
union all
select 'threat_events_archive', count(*) from threat_events_archive;
SQL
