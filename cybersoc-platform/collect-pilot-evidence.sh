#!/usr/bin/env bash
set -e

PILOT_ID="$1"

if [ -z "$PILOT_ID" ]; then
  echo "Usage: ./collect-pilot-evidence.sh PILOT-ID"
  exit 1
fi

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/pilot-evidence"
mkdir -p "$OUT_DIR"

TS=$(date +%F-%H%M%S)
OUT="$OUT_DIR/${PILOT_ID}-${TS}.txt"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

{
echo "CyberSOC Pilot Evidence"
echo "Pilot ID: $PILOT_ID"
echo "Collected: $(date)"
echo

echo "=== Pilot record ==="
$COMPOSE exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -P pager=off -c \"select * from soc_pilot_onboarding where id = '$PILOT_ID';\""

echo
echo "=== Log source ingestion health ==="
$COMPOSE exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -P pager=off -c \"select * from vw_log_source_ingestion_health;\""

echo
echo "=== Parser quality summary ==="
$COMPOSE exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -P pager=off -c \"select * from vw_parser_quality_summary;\""

echo
echo "=== Recent events ==="
$COMPOSE exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -P pager=off -c \"select timestamp, source, src_ip, dst_ip, vendor, product, normalized_source_type, parser_name, parser_quality, left(description,200) as description from threat_events where timestamp > now() - interval '24 hours' order by timestamp desc limit 30;\""

echo
echo "=== Recent alerts ==="
$COMPOSE exec -T postgres sh -c "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -P pager=off -c \"select created_at, rule_id, title, severity, source, status, left(description,200) as description from alerts order by created_at desc limit 30;\""
} > "$OUT"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into soc_pilot_evidence (
  id,
  pilot_id,
  evidence_type,
  evidence_text,
  evidence_file,
  collected_by,
  collected_at
)
values (
  'EVID-' || md5('$PILOT_ID-$OUT'),
  '$PILOT_ID',
  'pilot_validation_report',
  'Pilot evidence collected into $OUT',
  '$OUT',
  'soc',
  now()
)
on conflict (id) do nothing;

update soc_pilot_onboarding
set
  evidence_summary = 'Latest evidence file: $OUT',
  updated_at = now()
where id = '$PILOT_ID';

select * from soc_pilot_evidence
where pilot_id = '$PILOT_ID'
order by collected_at desc
limit 5;
SQL

echo "Evidence collected: $OUT"
