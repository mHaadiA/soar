#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
create table if not exists soc_integration_config (
  integration_id text primary key,
  integration_name text not null,
  integration_type text not null,
  base_url text,
  status text not null default 'not_configured',
  health_state text not null default 'unknown',
  secret_required boolean not null default false,
  secret_configured boolean not null default false,
  last_checked_at timestamptz,
  last_success_at timestamptz,
  warning text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into soc_integration_config (
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  warning,
  notes,
  updated_at
)
values
('grafana', 'Grafana', 'dashboard', 'http://10.50.35.186:3002', 'configured', 'healthy', false, false, null, 'Grafana is used as CyberSOC drill-down analytics.', now()),
('wazuh-manager', 'Wazuh Manager', 'endpoint_security', 'https://10.50.35.186:55000', 'configured', 'partial', true, false, 'Wazuh API secret not configured in backend env; showing container/status data only.', 'Use Wazuh for endpoint/server/AD telemetry and agent onboarding.', now()),
('wazuh-indexer', 'Wazuh Indexer', 'search_index', 'https://10.50.35.186:9200', 'configured', 'healthy', true, false, 'Indexer is container-level healthy; API/auth integration must be confirmed.', 'Do not expose Wazuh credentials in frontend.', now()),
('postgres', 'CyberSOC PostgreSQL', 'database', 'postgres:5432', 'configured', 'healthy', true, true, null, 'Primary CyberSOC operational database.', now()),
('redis', 'Redis', 'cache_queue', 'redis:6379', 'configured', 'unknown', false, false, null, 'Used by backend if enabled.', now()),
('api-shim', 'CyberSOC API Shim', 'api', 'http://api-shim:3101', 'configured', 'healthy', false, false, null, 'Frontend/api compatibility shim.', now()),
('backend', 'CyberSOC Backend', 'api', 'http://backend:3001', 'configured', 'healthy', false, false, null, 'Core backend API and syslog receiver.', now()),
('thehive', 'TheHive', 'case_management', null, 'not_configured', 'not_configured', true, false, 'TheHive API URL/key not configured.', 'When configured, CyberSOC can link/create cases.', now()),
('cortex', 'Cortex', 'enrichment', null, 'not_configured', 'not_configured', true, false, 'Cortex API URL/key not configured.', 'When configured, CyberSOC can enrich observables.', now()),
('misp', 'MISP', 'threat_intel', null, 'not_configured', 'not_configured', true, false, 'MISP URL/key not configured.', 'When configured, CyberSOC can sync IOCs and matches.', now()),
('prometheus', 'Prometheus', 'metrics', null, 'not_configured', 'not_configured', false, false, 'Prometheus endpoint not configured.', 'Optional infrastructure metrics source.', now()),
('fortianalyzer', 'FortiAnalyzer / Fortinet', 'syslog_source', 'syslog://10.50.35.186:5514', 'configured', 'watch', false, false, 'Confirm forwarding from FortiAnalyzer/FortiGate.', 'Firewall logs should arrive via backend syslog.', now()),
('waf', 'WAF', 'syslog_source', 'syslog://10.50.35.186:5514', 'configured', 'watch', false, false, 'Confirm WAF forwarding and parser mapping.', 'WAF logs should arrive via backend syslog.', now()),
('ad-windows', 'Active Directory / Windows Events', 'identity', 'wazuh://agents', 'partial', 'watch', false, false, 'Requires Wazuh agents / Winlogbeat / Windows event forwarding.', 'Used for identity threat monitoring.', now())
on conflict (integration_id) do update set
  integration_name = excluded.integration_name,
  integration_type = excluded.integration_type,
  base_url = excluded.base_url,
  status = excluded.status,
  health_state = excluded.health_state,
  secret_required = excluded.secret_required,
  secret_configured = excluded.secret_configured,
  warning = excluded.warning,
  notes = excluded.notes,
  updated_at = now();

create or replace view vw_soc_integration_config_status as
select
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  last_checked_at,
  last_success_at,
  warning,
  notes,
  updated_at
from soc_integration_config
order by
  case status
    when 'configured' then 1
    when 'partial' then 2
    when 'not_configured' then 3
    else 4
  end,
  integration_name;

select * from vw_soc_integration_config_status;
SQL

echo
echo "Integration configuration register created."
