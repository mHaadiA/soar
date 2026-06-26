#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

RUN_ID="DB-OPT-$(date +%Y%m%d-%H%M%S)"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Safe PostgreSQL Optimization"
echo "Run ID: $RUN_ID"
echo "============================================================"

echo
echo "=== 1. Register optimization run ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_db_optimization_runs (
  id,
  run_started_at,
  run_status,
  optimization_type,
  result_summary,
  created_at,
  updated_at
)
values (
  '$RUN_ID',
  now(),
  'running',
  'safe_indexes_vacuum_analyze',
  'Safe optimization run started.',
  now(),
  now()
)
on conflict (id) do nothing;
SQL

echo
echo "=== 2. Create safe indexes concurrently if missing ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
set statement_timeout = '30min';

create index concurrently if not exists idx_te_timestamp_desc
on threat_events (timestamp desc);

create index concurrently if not exists idx_te_source_timestamp
on threat_events (source, timestamp desc);

create index concurrently if not exists idx_te_srcip_timestamp
on threat_events (src_ip, timestamp desc);

create index concurrently if not exists idx_te_dstip_timestamp
on threat_events (dst_ip, timestamp desc);

create index concurrently if not exists idx_te_norm_source_timestamp
on threat_events (normalized_source_type, timestamp desc);

create index concurrently if not exists idx_te_parser_timestamp
on threat_events (parser_name, timestamp desc);

create index concurrently if not exists idx_alerts_created_status
on alerts (created_at desc, status);

create index concurrently if not exists idx_alerts_rule_created
on alerts (rule_id, created_at desc);

create index concurrently if not exists idx_alerts_severity_status
on alerts (severity, status, created_at desc);

create index concurrently if not exists idx_log_source_register_ip
on log_source_register (source_ip);

reset statement_timeout;
SQL

echo
echo "=== 3. Run VACUUM ANALYZE on key tables ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
vacuum analyze threat_events;
vacuum analyze alerts;
vacuum analyze integrations;
vacuum analyze log_source_register;
vacuum analyze soc_api_latency_measurements;
vacuum analyze soc_performance_snapshots;
SQL

echo
echo "=== 4. Record optimization result ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
update soc_db_optimization_runs
set
  run_completed_at = now(),
  run_status = 'completed',
  indexes_checked = 10,
  vacuum_analyze_tables = 6,
  result_summary = 'Safe indexes checked/created and VACUUM ANALYZE completed.',
  updated_at = now()
where id = '$RUN_ID';

select *
from soc_db_optimization_runs
where id = '$RUN_ID';

select
  schemaname,
  relname,
  indexrelname,
  idx_scan,
  pg_size_pretty(pg_relation_size(indexrelid)) as index_size
from pg_stat_user_indexes
where relname in ('threat_events','alerts','log_source_register')
order by relname, indexrelname;
SQL

echo
echo "Safe PostgreSQL optimization completed."
