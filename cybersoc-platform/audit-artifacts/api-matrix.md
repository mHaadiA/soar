# API Health Matrix

Generated: 2026-06-20T18:41:07.823Z

| Endpoint | HTTP | JSON | Envelope | Freshness | Sources | Warnings | Result | Reason |
| --- | ---: | --- | --- | --- | --- | --- | --- | --- |
| `/health` | 200 | yes | yes |  | postgres.connection, redis.connection, environment | none | pass |  |
| `/api/health` | 200 | yes | yes | awaiting_data | postgres.connection, redis.connection | none | pass |  |
| `/api/me` | 200 | yes | yes | awaiting_data | request.jwt | No authenticated user context supplied | pass |  |
| `/api/integrations/status` | 200 | yes | yes | awaiting_data | docker-compose-service-catalog, live-health-probes | none | pass |  |
| `/api/soc/integrations/registry` | 200 | yes | yes | awaiting_data | docker-compose-service-catalog, live-health-probes | none | pass |  |
| `/api/soc/source-health` | 200 | yes | yes | awaiting_data | live-health-probes | none | pass |  |
| `/api/soc/digital-twin` | 200 | yes | yes | fresh | postgres.assets, wazuh-manager.agents, wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links, live-health-probes | none | pass |  |
| `/api/soc/performance` | 200 | yes | yes | fresh | wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links, postgres.incidents.open, postgres.incidents.created_24h, postgres.incidents.closed_24h, postgres.alerts.mttd_minutes, postgres.soc_investigations.mtta_minutes, postgres.incidents.mttr_minutes, postgres.incidents.sla_breaches, postgres.incidents.sla_attainment_pct, wazuh-manager.agents, wazuh-indexer.vulnerabilities, wazuh-indexer.sca-alerts, prometheus.ready | MTTR unavailable: no resolved or closed incidents with completion timestamps<br>SLA attainment unavailable: no resolved or closed incidents with SLA due dates | pass |  |
| `/api/soc/geolocation/status` | 200 | yes | yes | awaiting_data | filesystem, node-module-resolution | GeoIP MMDB is not configured or not mounted<br>geoip2 package is not installed | pass |  |
| `/api/soc/attack-map` | 200 | yes | yes | fresh | wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links | GeoIP not configured; map plotting disabled until a licensed MMDB is mounted and geoip2 is installed<br>No public IP threat telemetry available in current live Wazuh/syslog/backend feeds | pass |  |
| `/api/alerts` | 200 | yes | yes | fresh | wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links | none | pass |  |
| `/api/incidents` | 200 | yes | yes | awaiting_data | postgres.incidents | none | pass |  |
| `/api/cases` | 200 | yes | yes | awaiting_data | postgres.incidents | none | pass |  |
| `/api/investigations` | 200 | yes | yes | awaiting_data | postgres.soc_investigations | none | pass |  |
| `/api/assets` | 200 | yes | yes | awaiting_data | postgres.assets, wazuh-manager.agents | none | pass |  |
| `/api/assets/summary` | 200 | yes | yes | awaiting_data | postgres.assets, wazuh-manager.agents | none | pass |  |
| `/api/log-sources` | 200 | yes | yes | awaiting_data | live-health-probes, postgres.threat_events | none | pass |  |
| `/api/parser-quality` | 200 | yes | yes | fresh | wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links, postgres.threat_events | none | pass |  |
| `/api/data-quality` | 200 | yes | yes | fresh | wazuh-indexer.wazuh-alerts-*, postgres.alerts, postgres.incidents.alert_links, live-health-probes | none | pass |  |
| `/api/wazuh/summary` | 200 | yes | yes | awaiting_data | wazuh-manager-api, wazuh-indexer | none | pass |  |
| `/api/wazuh/agents` | 200 | yes | yes | awaiting_data | wazuh-manager.agents | none | pass |  |
| `/api/wazuh/alerts` | 200 | yes | yes | awaiting_data | wazuh-indexer.wazuh-alerts-* | none | pass |  |
| `/api/wazuh/sca` | 200 | yes | yes | awaiting_data | wazuh-indexer.sca-alerts | none | pass |  |
| `/api/wazuh/vulnerabilities` | 200 | yes | yes | awaiting_data | wazuh-indexer.wazuh-states-vulnerabilities-* | none | pass |  |
| `/api/wazuh/fim` | 200 | yes | yes | awaiting_data | wazuh-indexer.fim-alerts | none | pass |  |
| `/api/wazuh/mitre` | 200 | yes | yes | awaiting_data | wazuh-indexer.mitre-alerts | none | pass |  |
| `/api/wazuh/active-response` | 200 | yes | yes | awaiting_data | wazuh-indexer.active-response-alerts | none | pass |  |
| `/api/thehive/status` | 200 | yes | yes | awaiting_data | thehive.http | none | pass |  |
| `/api/misp/status` | 200 | yes | yes | awaiting_data | misp.https | none | pass |  |
| `/api/cortex/status` | 200 | yes | yes | awaiting_data | cortex.http | none | pass |  |
| `/api/prometheus/status` | 200 | yes | yes | awaiting_data | prometheus.ready | none | pass |  |
| `/api/syslog/status` | 200 | yes | yes | awaiting_data | tcp-probe, postgres.threat_events | none | pass |  |
