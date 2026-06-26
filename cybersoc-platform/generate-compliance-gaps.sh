#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Compliance Gap Generator"
echo "============================================================"

$COMPOSE exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Partial or open control implementation gaps.
insert into soc_compliance_gaps (
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  evidence,
  created_at,
  updated_at
)
select
  'COMP-GAP-CONTROL-' || control_id,
  control_id,
  'Control not fully implemented: ' || control_title,
  'Control implementation status is ' || implementation_status || '.',
  case when risk_level = 'high' then 'high' else 'medium' end,
  responsible_team,
  'Complete implementation evidence and update control status.',
  current_date + 30,
  'open',
  'Control ID=' || control_id || ', domain=' || coalesce(control_domain,''),
  now(),
  now()
from soc_compliance_controls
where implementation_status not in ('implemented','accepted')
on conflict (id) do update set
  gap_description = excluded.gap_description,
  severity = excluded.severity,
  owner_team = excluded.owner_team,
  remediation_plan = excluded.remediation_plan,
  evidence = excluded.evidence,
  gap_status = 'open',
  updated_at = now();

-- Data quality gaps.
insert into soc_compliance_gaps (
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  evidence,
  created_at,
  updated_at
)
select
  'COMP-GAP-DATA-QUALITY',
  'SOC-003',
  'Data quality score below target',
  'Data quality score is below target threshold of 80.',
  'medium',
  'Detection Engineering',
  'Review parser hardening findings and improve field normalization.',
  current_date + 14,
  'open',
  'Current score=' || coalesce(data_quality_score::text, 'null'),
  now(),
  now()
from vw_day25_data_quality_score
where coalesce(data_quality_score, 0) < 80
on conflict (id) do update set
  gap_description = excluded.gap_description,
  evidence = excluded.evidence,
  gap_status = 'open',
  updated_at = now();

-- Detection QA gaps.
insert into soc_compliance_gaps (
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  evidence,
  created_at,
  updated_at
)
select
  'COMP-GAP-DETECTION-QA',
  'SOC-004',
  'Detection QA has failed tests',
  'Latest detection QA run has failed synthetic tests.',
  'high',
  'Detection Engineering',
  'Review failed test cases, detection thresholds, and promotion scripts.',
  current_date + 7,
  'open',
  'Failed tests=' || latest_failed_tests,
  now(),
  now()
from vw_day24_detection_qa_score
where coalesce(latest_failed_tests, 0) > 0
on conflict (id) do update set
  evidence = excluded.evidence,
  gap_status = 'open',
  updated_at = now();

-- Pending management signoffs.
insert into soc_compliance_gaps (
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  evidence,
  created_at,
  updated_at
)
select
  'COMP-GAP-SIGNOFFS',
  'AUD-002',
  'Management signoffs pending',
  'One or more management signoffs are pending.',
  'medium',
  'SOC Manager / Compliance',
  'Review and complete pending management signoffs.',
  current_date + 14,
  'open',
  'Pending signoffs=' || count(*),
  now(),
  now()
from soc_management_signoffs
where signoff_status <> 'signed_off'
having count(*) > 0
on conflict (id) do update set
  evidence = excluded.evidence,
  gap_status = 'open',
  updated_at = now();

-- Evidence collection not yet run.
insert into soc_compliance_gaps (
  id,
  control_ref,
  gap_title,
  gap_description,
  severity,
  owner_team,
  remediation_plan,
  target_date,
  gap_status,
  evidence,
  created_at,
  updated_at
)
select
  'COMP-GAP-EVIDENCE-RUN',
  'AUD-001',
  'Compliance evidence run not found',
  'No completed compliance evidence run exists.',
  'medium',
  'Compliance / SOC',
  'Run collect-compliance-evidence.sh and verify evidence output.',
  current_date + 7,
  'open',
  'No completed evidence run.',
  now(),
  now()
where not exists (
  select 1 from soc_compliance_evidence_runs where run_status = 'completed'
)
on conflict (id) do update set
  gap_status = 'open',
  updated_at = now();

select control_ref, gap_title, severity, owner_team, gap_status, target_date
from soc_compliance_gaps
order by
  case severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
  target_date;
SQL
