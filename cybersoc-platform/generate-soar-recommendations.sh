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
-- Recommendations from pending blocklist requests
insert into soc_soar_recommendations (
  id,
  ioc_id,
  recommendation_type,
  target_control,
  indicator_type,
  indicator_value,
  severity,
  confidence,
  reason,
  status,
  created_by
)
select
  'SOAR-REC-' || md5('blocklist-' || b.id),
  b.ioc_id,
  case
    when b.indicator_type = 'ip' then 'block_ip'
    when b.indicator_type = 'domain' then 'block_domain'
    when b.indicator_type = 'url' then 'block_url'
    else 'review_indicator'
  end,
  b.target_control,
  b.indicator_type,
  b.indicator_value,
  coalesce(i.severity, 'medium'),
  coalesce(i.confidence, 50),
  coalesce(b.reason, 'Blocklist request generated from threat intelligence workflow'),
  'pending_review',
  'blocklist-workflow'
from soc_blocklist_requests b
left join soc_threat_iocs i on i.id = b.ioc_id
where b.approval_status = 'pending'
on conflict (id) do nothing;

-- Recommendations from IOC alerts
insert into soc_soar_recommendations (
  id,
  alert_id,
  recommendation_type,
  target_control,
  indicator_type,
  indicator_value,
  severity,
  confidence,
  reason,
  status,
  created_by
)
select
  'SOAR-REC-' || md5('alert-' || a.id),
  a.id,
  case
    when a.source ~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' then 'block_ip'
    when a.source like 'http%' then 'block_url'
    else 'review_indicator'
  end,
  case
    when a.source like 'http%' then 'waf_proxy'
    else 'firewall'
  end,
  case
    when a.source ~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' then 'ip'
    when a.source like 'http%' then 'url'
    else 'unknown'
  end,
  a.source,
  a.severity,
  coalesce(a.confidence, 75),
  'IOC alert requires containment review: ' || left(a.description, 1000),
  'pending_review',
  'alert-correlation'
from alerts a
where a.rule_id = 'DET-020'
  and a.status = 'open'
  and a.created_at > now() - interval '24 hours'
on conflict (id) do nothing;

insert into soc_soar_audit_log (
  id,
  entity_type,
  entity_id,
  action,
  actor,
  details
)
select
  'AUD-' || md5(id || '-created'),
  'recommendation',
  id,
  'created',
  'soar-engine',
  reason
from soc_soar_recommendations
where created_at > now() - interval '5 minutes'
on conflict (id) do nothing;

select
  recommendation_type,
  target_control,
  indicator_type,
  severity,
  status,
  count(*) as recommendations
from soc_soar_recommendations
group by recommendation_type, target_control, indicator_type, severity, status
order by recommendations desc;
SQL
