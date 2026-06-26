# Real Data Coverage Report

No fake data was introduced in this repair.

Live/real sources used:

- Wazuh Manager API for agent and manager status.
- Wazuh Indexer for alerts, MITRE, SCA, FIM, vulnerabilities, and active-response category searches.
- Wazuh Indexer alert documents persisted into `postgres.threat_events` by `POST /api/soc/admin/sync-wazuh-threat-events` / `scripts/sync_wazuh_threat_events.sh`.
- PostgreSQL for incidents, investigations, alerts, assets, and persisted event/case state.
- Live health probes for integrations and source health.
- TCP/HTTP probes for syslog, TheHive, MISP, Cortex, Prometheus, Redis, PostgreSQL, Cassandra, Elasticsearch, and proxy/backend health.

Truthful null/empty states:

- GeoIP and public IP attack-map plotting are not configured.
- MTTD, MTTA, and SLA breach count are now calculated from real persisted timestamps where available.
- MTTR and SLA attainment are null because no resolved/closed incidents have completion timestamps and SLA due dates.
- Parser quality and data quality are now populated from 500 real Wazuh-derived `threat_events` rows. Latest synced event: `2026-06-20T18:39:11.794Z`.

Data provenance warning:

The database contains many older persisted incident/alert records, including obvious test/IOC-like strings and large port-scan incident volume. I did not delete or relabel persisted records because they are real database records, but their provenance must be reviewed before using this as production evidence.

Operational note:

The Wazuh-to-`threat_events` sync is currently an operator-run script. Schedule `scripts/sync_wazuh_threat_events.sh` if parser/data-quality freshness must be maintained automatically.
