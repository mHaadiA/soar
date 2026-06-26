#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

CYCLE_ID="${1:-EXEC-REVIEW-$(date +%Y%m)}"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_management_decisions (
  id,
  review_cycle_id,
  decision_area,
  decision_title,
  decision_detail,
  decision_status,
  decision_owner,
  target_date,
  evidence,
  created_at,
  updated_at
)
select
  '$CYCLE_ID-DEC-DATA-QUALITY',
  '$CYCLE_ID',
  'Data Quality',
  'Improve SIEM parser and normalization quality',
  'Data quality score is below executive target. Parser hardening should be prioritized.',
  'open',
  'Detection Engineering',
  current_date + 30,
  'vw_day25_data_quality_score',
  now(),
  now()
where coalesce((select data_quality_score from vw_day25_data_quality_score), 0) < 80
on conflict (id) do update set
  decision_detail = excluded.decision_detail,
  decision_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_management_decisions (
  id,
  review_cycle_id,
  decision_area,
  decision_title,
  decision_detail,
  decision_status,
  decision_owner,
  target_date,
  evidence,
  created_at,
  updated_at
)
select
  '$CYCLE_ID-DEC-DETECTION-QA',
  '$CYCLE_ID',
  'Detection Engineering',
  'Resolve failed detection QA tests',
  'Synthetic detection QA has failed tests. Detection engineering should review rules and promotion logic.',
  'open',
  'Detection Engineering',
  current_date + 14,
  'vw_day24_detection_qa_score',
  now(),
  now()
where coalesce((select latest_failed_tests from vw_day24_detection_qa_score), 0) > 0
on conflict (id) do update set
  decision_detail = excluded.decision_detail,
  decision_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_management_decisions (
  id,
  review_cycle_id,
  decision_area,
  decision_title,
  decision_detail,
  decision_status,
  decision_owner,
  target_date,
  evidence,
  created_at,
  updated_at
)
select
  '$CYCLE_ID-DEC-COMPLIANCE-GAPS',
  '$CYCLE_ID',
  'Compliance',
  'Close open compliance gaps',
  'Compliance gaps remain open and require owner tracking before regulator or audit submission.',
  'open',
  'SOC Manager / Compliance',
  current_date + 30,
  'vw_compliance_gap_queue',
  now(),
  now()
where coalesce((select open_compliance_gaps from vw_day26_compliance_score), 0) > 0
on conflict (id) do update set
  decision_detail = excluded.decision_detail,
  decision_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

insert into soc_management_decisions (
  id,
  review_cycle_id,
  decision_area,
  decision_title,
  decision_detail,
  decision_status,
  decision_owner,
  target_date,
  evidence,
  created_at,
  updated_at
)
select
  '$CYCLE_ID-DEC-STALE-SOURCES',
  '$CYCLE_ID',
  'Log Source Coverage',
  'Resolve stale log sources',
  'One or more log sources are stale or not sending events. Infrastructure and SOC should validate forwarding.',
  'open',
  'SOC / Infrastructure',
  current_date + 14,
  'vw_log_source_ingestion_health',
  now(),
  now()
where coalesce((select stale_log_sources from vw_day21_steady_state_score), 0) > 0
on conflict (id) do update set
  decision_detail = excluded.decision_detail,
  decision_status = 'open',
  evidence = excluded.evidence,
  updated_at = now();

select
  id,
  decision_area,
  decision_title,
  decision_owner,
  target_date,
  decision_status,
  evidence
from soc_management_decisions
where review_cycle_id = '$CYCLE_ID'
order by target_date, decision_area;
SQL
