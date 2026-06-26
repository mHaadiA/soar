# SOC Performance Fix Report

Backup path: `./backups/e2e_brutal_audit_fix_20260620_093751`

## Fixes
- Removed the hard dependency on the missing `vw_day21_steady_state_soc_metrics` view from the legacy SOC route.
- Updated frontend API mapping from `/api/soc/soc-performance` to `/api/soc/performance`.
- Added explicit KPI parsing for alerts, incidents, MTTD, MTTA, MTTR, SLA, Wazuh agents, SCA failures, and vulnerabilities.
- MTTD, MTTA, and SLA breach count are now calculated from real persisted timestamps.
- MTTR and SLA attainment now remain null with exact reasons when there are no resolved/closed incidents with completion timestamps and SLA due dates.

## Live Data Sources
- Wazuh Indexer `wazuh-alerts-*`
- Wazuh Manager `/agents`
- PostgreSQL `alerts` and `incidents`
- Wazuh vulnerability/SCA indices where available
- Prometheus readiness endpoint

## Validation Result
`GET http://127.0.0.1/api/soc/performance` returned HTTP 200 JSON with fresh Wazuh telemetry:
- `alerts_24h`: 501
- `mttd_minutes`: 0
- `mtta_minutes`: 5.01
- `sla.breaches`: 14701
- `wazuh_agents_total`: 1
- `wazuh_agents_active`: 1
- Freshness latest event in final validation: `2026-06-20T15:57:12.155Z`
- `mttr_minutes` and `sla_attainment_pct` remain null because no closed/resolved incident completion timestamps are available.

Security warning: Wazuh default credentials are configured for development and must be changed before production.
