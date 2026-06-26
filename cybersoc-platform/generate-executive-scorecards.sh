#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

CYCLE_ID="${1:-EXEC-REVIEW-$(date +%Y%m)}"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Executive Scorecard Generator"
echo "Cycle: $CYCLE_ID"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_executive_scorecards (
  id,
  review_cycle_id,
  scorecard_area,
  metric_name,
  metric_value,
  metric_unit,
  target_value,
  score_status,
  executive_commentary,
  evidence_source,
  created_at,
  updated_at
)
values
(
  '$CYCLE_ID-EVENTS-24H',
  '$CYCLE_ID',
  'Security Monitoring',
  'Events last 24 hours',
  coalesce((select events_24h from vw_day21_steady_state_score), 0),
  'events',
  1,
  case when coalesce((select events_24h from vw_day21_steady_state_score), 0) > 0 then 'normal' else 'attention' end,
  'Shows whether CyberSOC is receiving operational telemetry.',
  'vw_day21_steady_state_score',
  now(),
  now()
),
(
  '$CYCLE_ID-ALERTS-24H',
  '$CYCLE_ID',
  'Detection',
  'Alerts last 24 hours',
  coalesce((select alerts_24h from vw_day21_steady_state_score), 0),
  'alerts',
  0,
  'normal',
  'Shows current alert volume for SOC review.',
  'vw_day21_steady_state_score',
  now(),
  now()
),
(
  '$CYCLE_ID-OPEN-INCIDENTS',
  '$CYCLE_ID',
  'Incident Management',
  'Open incidents',
  coalesce((select open_incidents from vw_day21_steady_state_score), 0),
  'incidents',
  0,
  case when coalesce((select open_incidents from vw_day21_steady_state_score), 0) > 0 then 'attention' else 'normal' end,
  'Open incidents requiring SOC or management visibility.',
  'vw_day21_steady_state_score',
  now(),
  now()
),
(
  '$CYCLE_ID-ACTIVE-SOURCES',
  '$CYCLE_ID',
  'Log Source Coverage',
  'Active log sources',
  coalesce((select active_log_sources from vw_day21_steady_state_score), 0),
  'sources',
  1,
  case when coalesce((select active_log_sources from vw_day21_steady_state_score), 0) > 0 then 'normal' else 'attention' end,
  'Active sources indicate operational ingestion coverage.',
  'vw_day21_steady_state_score',
  now(),
  now()
),
(
  '$CYCLE_ID-STALE-SOURCES',
  '$CYCLE_ID',
  'Log Source Coverage',
  'Stale log sources',
  coalesce((select stale_log_sources from vw_day21_steady_state_score), 0),
  'sources',
  0,
  case when coalesce((select stale_log_sources from vw_day21_steady_state_score), 0) > 0 then 'attention' else 'normal' end,
  'Stale sources require infrastructure/SOC follow-up.',
  'vw_day21_steady_state_score',
  now(),
  now()
),
(
  '$CYCLE_ID-DATA-QUALITY',
  '$CYCLE_ID',
  'Data Quality',
  'SIEM data quality score',
  coalesce((select data_quality_score from vw_day25_data_quality_score), 0),
  'percent',
  80,
  case when coalesce((select data_quality_score from vw_day25_data_quality_score), 0) >= 80 then 'normal' else 'attention' end,
  'Data quality score summarizes parser and normalization coverage.',
  'vw_day25_data_quality_score',
  now(),
  now()
),
(
  '$CYCLE_ID-DETECTION-QA-FAIL',
  '$CYCLE_ID',
  'Detection Engineering',
  'Detection QA failed tests',
  coalesce((select latest_failed_tests from vw_day24_detection_qa_score), 0),
  'tests',
  0,
  case when coalesce((select latest_failed_tests from vw_day24_detection_qa_score), 0) > 0 then 'attention' else 'normal' end,
  'Failed detection QA tests require detection engineering action.',
  'vw_day24_detection_qa_score',
  now(),
  now()
),
(
  '$CYCLE_ID-COMPLIANCE',
  '$CYCLE_ID',
  'Compliance',
  'Compliance implementation percent',
  coalesce((select compliance_implementation_percent from vw_day26_compliance_score), 0),
  'percent',
  90,
  case when coalesce((select compliance_implementation_percent from vw_day26_compliance_score), 0) >= 90 then 'normal' else 'attention' end,
  'Compliance score reflects implemented SOC controls.',
  'vw_day26_compliance_score',
  now(),
  now()
),
(
  '$CYCLE_ID-COMPLIANCE-GAPS',
  '$CYCLE_ID',
  'Compliance',
  'Open compliance gaps',
  coalesce((select open_compliance_gaps from vw_day26_compliance_score), 0),
  'gaps',
  0,
  case when coalesce((select open_compliance_gaps from vw_day26_compliance_score), 0) > 0 then 'attention' else 'normal' end,
  'Open compliance gaps require owner action and management tracking.',
  'vw_day26_compliance_score',
  now(),
  now()
)
on conflict (id) do update set
  metric_value = excluded.metric_value,
  target_value = excluded.target_value,
  score_status = excluded.score_status,
  executive_commentary = excluded.executive_commentary,
  evidence_source = excluded.evidence_source,
  updated_at = now();

select
  scorecard_area,
  metric_name,
  metric_value,
  metric_unit,
  target_value,
  score_status,
  executive_commentary
from soc_executive_scorecards
where review_cycle_id = '$CYCLE_ID'
order by scorecard_area, metric_name;
SQL
