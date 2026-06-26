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
insert into alerts (
  id, title, severity, status, source, created_at, description,
  rule_id, mitre_tactic, mitre_technique, confidence,
  dedup_key, event_count, first_seen, last_seen
)
select
  'AL-' || md5('DET-020-' || i.id || '-' || date_trunc('minute', m.matched_at)::text),
  'Threat Intelligence IOC Match',
  case
    when i.severity in ('critical','high','medium','low') then i.severity
    else 'high'
  end,
  'open',
  coalesce(m.matched_value, i.indicator_value),
  max(m.matched_at),
  left(
    count(*)::text || ' event(s) matched IOC' ||
    ' | type=' || i.indicator_type ||
    ' | value=' || i.indicator_value ||
    ' | source=' || i.source_name ||
    ' | confidence=' || i.confidence::text ||
    ' | field=' || coalesce(max(m.matched_field), 'unknown') ||
    ' | context=' || coalesce(max(m.match_context), ''),
    2000
  ),
  'DET-020',
  'Command and Control',
  'T1071',
  greatest(coalesce(i.confidence, 50), coalesce(max(m.confidence), 50)),
  md5('DET-020-' || i.id || '-' || date_trunc('minute', m.matched_at)::text),
  count(*),
  min(m.matched_at),
  max(m.matched_at)
from soc_ioc_matches m
join soc_threat_iocs i on i.id = m.ioc_id
where m.status = 'new'
  and m.matched_at > now() - interval '24 hours'
group by i.id, i.indicator_type, i.indicator_value, i.source_name, i.confidence, i.severity, date_trunc('minute', m.matched_at), coalesce(m.matched_value, i.indicator_value)
on conflict (id) do nothing;

update soc_ioc_matches
set status = 'alerted',
    updated_at = now()
where status = 'new'
  and matched_at > now() - interval '24 hours';

select rule_id, title, severity, count(*) as alerts
from alerts
where created_at > now() - interval '24 hours'
  and rule_id = 'DET-020'
group by rule_id, title, severity
order by alerts desc;
SQL
