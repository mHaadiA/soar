#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 20 Go-Live Handover Check"
echo "============================================================"

echo
echo "=== 1. API health ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day20-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "=== 2. Generate shift handover and final go-live package ==="
./generate-shift-handover-report.sh "Day 20 Validation Shift" "SOC Analyst"
./generate-final-go-live-package.sh >/tmp/day20-go-live-package.out
tail -5 /tmp/day20-go-live-package.out

echo
echo "=== 3. Day 20 database status ==="
docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select * from vw_day20_go_live_score;
select * from vw_day20_final_operations_score;

select
  id,
  package_area,
  package_item,
  status,
  package_readiness,
  owner_name,
  signed_off_by
from vw_go_live_package_detail
order by id;

select
  checklist_area,
  frequency,
  owner_role,
  checklist_items,
  required_items
from vw_shift_checklist_status;

select
  shift_date,
  shift_name,
  analyst_name,
  execution_status,
  evidence,
  completed_at
from vw_recent_shift_handover
limit 5;
SQL

echo
echo "=== 4. Required Day 20 files ==="
ls -lh \
  SOC-ANALYST-OPERATING-PROCEDURE.md \
  generate-shift-handover-report.sh \
  generate-final-go-live-package.sh \
  go-live-package-action.sh \
  grafana-dashboards/day20-go-live-handover-dashboard.json

echo
echo "=== 5. Latest reports ==="
ls -lh reports/handover 2>/dev/null | tail -5 || true
ls -lh reports/go-live 2>/dev/null | tail -5 || true

echo
echo "============================================================"
echo "DAY 20 RESULT"
echo "============================================================"
echo "PASS: Day 20 production pilot handover and SOC operations package created."
echo "Review pending package items and signoffs before formal go-live."
echo "============================================================"
