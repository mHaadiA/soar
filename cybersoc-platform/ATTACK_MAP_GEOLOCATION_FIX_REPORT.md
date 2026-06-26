# Attack Map Geolocation Fix Report

Backup path: `./backups/soc_ui_realdata_fix_20260619_091534`

## Fixes
- Added `/api/soc/attack-map`.
- Repaired `/api/soc/geolocation/status`.
- Added `scripts/configure_geolocation.sh`.
- Private IPs are classified as `internal`, not as geolocation failures.
- The frontend now shows GeoIP status, source status, public IP event count, internal-only count, latest event time, and setup instructions.

## Live Data Sources
- Wazuh Indexer alerts
- PostgreSQL persisted alerts
- Syslog/backend ingestion status

## Validation Result
`GET http://127.0.0.1/api/soc/attack-map` returned HTTP 200 JSON:
- `status`: degraded
- `public_ip_event_count`: 0
- `internal_only_count`: 186
- last event: `2026-06-19T09:31:10.208Z`

Remaining degraded reason: no GeoLite2 City MMDB is mounted and `geoip2` is not installed. The UI disables map plotting and shows `No public IP threat telemetry available` rather than drawing fake arcs.

Setup:
`scripts/configure_geolocation.sh /path/to/GeoLite2-City.mmdb`

Do not download MaxMind data unless `MAXMIND_LICENSE_KEY` is configured.
