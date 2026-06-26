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
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
-- Failed test findings
insert into soc_detection_qa_findings (
  id,
  finding_area,
  finding_title,
  rule_id,
  severity,
  finding_status,
  recommendation,
  evidence,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'DQA-FINDING-FAILED-' || md5(test_case_id || '-' || rule_id),
  'synthetic_test_failure',
  'Synthetic detection test failed: ' || test_case_id,
  rule_id,
  case
    when expected_severity = 'critical' then 'high'
    when expected_severity = 'high' then 'high'
    else 'medium'
  end,
  'open',
  'Review detection rule, alert promotion script, thresholds, and parser prerequisites.',
  result_summary || ' Matched alerts: ' || coalesce(matched_alert_ids, 'none'),
  'Detection Engineering',
  current_date + 7,
  now(),
  now()
from soc_detection_test_results r
where result_status = 'fail'
  and executed_at > now() - interval '24 hours'
on conflict (id) do update set
  evidence = excluded.evidence,
  finding_status = 'open',
  updated_at = now();

-- Unmapped MITRE findings
insert into soc_detection_qa_findings (
  id,
  finding_area,
  finding_title,
  rule_id,
  severity,
  finding_status,
  recommendation,
  evidence,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'DQA-FINDING-MITRE-' || md5(coalesce(mitre_tactic,'') || '-' || coalesce(mitre_technique,'')),
  'mitre_mapping',
  'Unmapped MITRE coverage observed',
  null,
  'medium',
  'open',
  'Map alert classes to MITRE tactic and technique where appropriate.',
  'MITRE tactic=' || coalesce(mitre_tactic,'') || ', technique=' || coalesce(mitre_technique,'') || ', alerts_7d=' || alert_count_7d,
  'Detection Engineering',
  current_date + 14,
  now(),
  now()
from soc_mitre_coverage
where coverage_status = 'unmapped'
on conflict (id) do update set
  evidence = excluded.evidence,
  updated_at = now();

-- High noise findings
insert into soc_detection_qa_findings (
  id,
  finding_area,
  finding_title,
  rule_id,
  severity,
  finding_status,
  recommendation,
  evidence,
  owner_team,
  target_date,
  created_at,
  updated_at
)
select
  'DQA-FINDING-NOISE-' || md5(coalesce(rule_id,'NO_RULE') || '-' || coalesce(alert_title,'')),
  'alert_noise',
  'High-noise detection requires review: ' || coalesce(alert_title, 'Unknown alert'),
  rule_id,
  case when severity in ('critical','high') then 'high' else 'medium' end,
  'open',
  'Review tuning candidate. Adjust threshold, parser logic, allowlist, or suppression proposal only after approval.',
  'Alerts 24h=' || alert_count_24h || ', alerts 7d=' || alert_count_7d || ', source=' || coalesce(source,''),
  'Detection Engineering',
  current_date + 7,
  now(),
  now()
from soc_alert_tuning_candidates
where status = 'pending_review'
  and alert_count_24h >= 100
on conflict (id) do update set
  evidence = excluded.evidence,
  updated_at = now();

select
  finding_area,
  severity,
  finding_status,
  count(*) as findings
from soc_detection_qa_findings
group by finding_area, severity, finding_status
order by finding_area, severity;
SQL
