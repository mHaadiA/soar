#!/usr/bin/env bash
set -e

ITEM_ID="$1"

if [ -z "$ITEM_ID" ]; then
  echo "Usage: ./collect-rollout-evidence.sh ROLLOUT-ITEM-ID"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

TS=$(date +%F-%H%M%S)
OUT_DIR="reports/rollout-evidence"
OUT="$OUT_DIR/$ITEM_ID-$TS.md"

mkdir -p "$OUT_DIR"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

run_psql() {
  $COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off'
}

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

SAFE_ITEM_ID=$(sql_escape "$ITEM_ID")
SAFE_OUT=$(sql_escape "$OUT")

{
  echo "# CyberSOC Rollout Evidence"
  echo
  echo "**Generated:** $(date)"
  echo "**Item ID:** $ITEM_ID"
  echo
  echo "## 1. Rollout Item"
} > "$OUT"

run_psql <<SQL >> "$OUT" 2>> "$OUT" || echo "Rollout item query skipped." >> "$OUT"
select *
from soc_rollout_items
where id = '$SAFE_ITEM_ID';
SQL

{
  echo
  echo "## 2. Matching Ingestion Health"
} >> "$OUT"

run_psql <<SQL >> "$OUT" 2>> "$OUT" || echo "Ingestion health query skipped." >> "$OUT"
select h.*
from vw_log_source_ingestion_health h
join soc_rollout_items r
  on h.source_ip = r.source_ip
where r.id = '$SAFE_ITEM_ID';
SQL

{
  echo
  echo "## 3. Recent Matching Events"
} >> "$OUT"

run_psql <<SQL >> "$OUT" 2>> "$OUT" || echo "Recent events query skipped." >> "$OUT"
select
  te.timestamp,
  te.source,
  te.src_ip,
  te.dst_ip,
  te.vendor,
  te.product,
  te.normalized_source_type,
  te.parser_name,
  te.parser_quality,
  left(te.description, 300) as description
from threat_events te
join soc_rollout_items r
  on te.source = r.source_ip
  or te.src_ip = r.source_ip
  or te.dst_ip = r.source_ip
  or te.destination = r.source_ip
where r.id = '$SAFE_ITEM_ID'
  and te.timestamp > now() - interval '24 hours'
order by te.timestamp desc
limit 50;
SQL

{
  echo
  echo "## 4. Parser Quality Summary"
} >> "$OUT"

run_psql <<'SQL' >> "$OUT" 2>> "$OUT" || echo "Parser quality query skipped." >> "$OUT"
select *
from vw_parser_quality_summary
order by events_24h desc
limit 20;
SQL

run_psql <<SQL
insert into soc_rollout_evidence (
  id,
  wave_id,
  item_id,
  evidence_type,
  evidence_file,
  evidence_summary,
  collected_by,
  collected_at
)
select
  'ROLL-EVID-' || md5('$SAFE_OUT'),
  wave_id,
  id,
  'rollout_validation',
  '$SAFE_OUT',
  'Rollout evidence collected.',
  'soc',
  now()
from soc_rollout_items
where id = '$SAFE_ITEM_ID'
on conflict (id) do nothing;

update soc_rollout_items
set
  evidence_file = '$SAFE_OUT',
  evidence_summary = 'Latest rollout evidence: $SAFE_OUT',
  updated_at = now()
where id = '$SAFE_ITEM_ID';

select id, wave_id, item_id, evidence_type, evidence_file, collected_at
from soc_rollout_evidence
where item_id = '$SAFE_ITEM_ID'
order by collected_at desc
limit 5;
SQL

echo "Rollout evidence generated: $OUT"
ls -lh "$OUT"
