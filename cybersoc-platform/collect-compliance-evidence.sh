#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

RUN_ID="COMP-EVID-$(date +%Y%m%d-%H%M%S)"
OUT_DIR="reports/compliance-evidence/$RUN_ID"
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

SAFE_RUN_ID=$(sql_escape "$RUN_ID")
SAFE_OUT_DIR=$(sql_escape "$OUT_DIR")

echo "============================================================"
echo "CyberSOC Compliance Evidence Collection"
echo "Run ID: $RUN_ID"
echo "============================================================"

run_psql <<SQL
insert into soc_compliance_evidence_runs (
  id,
  run_started_at,
  run_status,
  output_dir,
  notes,
  created_at,
  updated_at
)
values (
  '$SAFE_RUN_ID',
  now(),
  'running',
  '$SAFE_OUT_DIR',
  'Compliance evidence collection started.',
  now(),
  now()
)
on conflict (id) do nothing;
SQL

echo
echo "=== 1. Collect platform health evidence ==="

{
  echo "# Platform Health Evidence"
  echo
  echo "Generated: $(date)"
  echo
  echo "## API Health"
  for ep in /api/health /api/threats /api/executive/metrics; do
    curl -k -s -o /tmp/compliance-api.out \
      -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
      "https://127.0.0.1$ep" || true
    head -c 500 /tmp/compliance-api.out || true
    echo
  done

  echo
  echo "## Container Status"
  docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' || true
} > "$OUT_DIR/platform-health.md"

echo
echo "=== 2. Collect database/view evidence ==="

collect_sql() {
  local name="$1"
  local query="$2"
  local file="$OUT_DIR/$name.txt"

  echo "Collecting: $name"

  run_psql <<SQL > "$file" 2>&1 || true
$query
SQL
}

collect_sql "log-source-ingestion-health" "select * from vw_log_source_ingestion_health;"
collect_sql "data-quality-score" "select * from vw_day25_data_quality_score;"
collect_sql "parser-hardening-queue" "select * from vw_parser_hardening_queue limit 100;"
collect_sql "detection-qa-score" "select * from vw_day24_detection_qa_score;"
collect_sql "mitre-coverage-summary" "select * from vw_mitre_coverage_summary;"
collect_sql "daily-operations-summary" "select * from vw_daily_operations_summary limit 30;"
collect_sql "sla-monitoring-queue" "select * from vw_sla_monitoring_queue limit 100;"
collect_sql "threat-intel-kpis" "select * from vw_ti_kpis;"
collect_sql "soar-kpis" "select * from vw_soar_kpis;"
collect_sql "vulnerability-kpis" "select * from vw_vulnerability_kpis;"
collect_sql "audit-evidence-detail" "select * from vw_audit_evidence_detail limit 100;"
collect_sql "management-signoff-queue" "select * from vw_management_signoff_queue;"
collect_sql "governance-score" "select * from vw_phase22_governance_score;"
collect_sql "rollout-score" "select * from vw_day23_rollout_score;"
collect_sql "retention-policy" "select * from soc_retention_policy order by id;"

echo
echo "=== 3. Register evidence files ==="

for file in "$OUT_DIR"/*; do
  [ -f "$file" ] || continue

  base=$(basename "$file")
  evidence_title="$base"
  safe_file=$(sql_escape "$file")
  safe_title=$(sql_escape "$evidence_title")

  run_psql <<SQL >/dev/null
insert into soc_compliance_evidence_items (
  id,
  run_id,
  requirement_id,
  control_ref,
  evidence_title,
  evidence_file,
  evidence_status,
  evidence_summary,
  collected_by,
  collected_at
)
values (
  'COMP-EVID-ITEM-' || md5('$safe_file'),
  '$SAFE_RUN_ID',
  null,
  null,
  '$safe_title',
  '$safe_file',
  'collected',
  'Evidence file collected by Day 26 automation.',
  'SOC Automation',
  now()
)
on conflict (id) do nothing;
SQL
done

run_psql <<SQL
update soc_compliance_evidence_runs
set
  run_completed_at = now(),
  run_status = 'completed',
  total_evidence_items = (select count(*) from soc_compliance_evidence_items where run_id = '$SAFE_RUN_ID'),
  collected_items = (select count(*) from soc_compliance_evidence_items where run_id = '$SAFE_RUN_ID' and evidence_status = 'collected'),
  failed_items = (select count(*) from soc_compliance_evidence_items where run_id = '$SAFE_RUN_ID' and evidence_status = 'failed'),
  updated_at = now()
where id = '$SAFE_RUN_ID';

insert into soc_audit_evidence_register (
  id,
  evidence_area,
  evidence_title,
  framework_name,
  control_reference,
  evidence_file,
  evidence_summary,
  collected_by,
  collection_date,
  retention_until,
  status,
  created_at,
  updated_at
)
values (
  'AUD-EVID-COMP-' || md5('$SAFE_OUT_DIR'),
  'compliance',
  'CyberSOC compliance evidence run',
  'CyberSOC Governance Controls',
  'DAY26-COMPLIANCE-EVIDENCE',
  '$SAFE_OUT_DIR',
  'Automated compliance evidence collection run.',
  'SOC Automation',
  current_date,
  current_date + 365,
  'collected',
  now(),
  now()
)
on conflict (id) do nothing;

select id, run_status, total_evidence_items, collected_items, failed_items, output_dir
from soc_compliance_evidence_runs
where id = '$SAFE_RUN_ID';
SQL

echo
echo "Compliance evidence collected in: $OUT_DIR"
ls -lh "$OUT_DIR"
