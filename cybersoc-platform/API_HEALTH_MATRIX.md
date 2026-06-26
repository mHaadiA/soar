# API Health Matrix

Source artifact: `audit-artifacts/api-matrix.md`

Summary:

- Endpoints tested: 32
- Passed: 32
- Failed: 0
- All audited endpoints returned JSON.
- No audited endpoint returned a blank body, HTML login page, frontend HTML, or raw stack trace.

Truthful degraded or awaiting states:

- `/api/soc/performance`: MTTD, MTTA, and SLA breach count are calculated from real persisted workflow/incident data. MTTR and SLA attainment are null because there are no resolved/closed incidents with completion timestamps and SLA due dates.
- `/api/soc/geolocation/status`: GeoIP MMDB is not mounted and `geoip2` is not installed.
- `/api/soc/attack-map`: no public IP threat telemetry and GeoIP is not configured.
- `/api/parser-quality`: now populated from real Wazuh-derived `threat_events`; current score is 90 with 500 parsed events.
- `/api/data-quality`: now populated from real Wazuh-derived `threat_events`; current score is 100 with 500 normalized/contextual events.

Full matrix is stored in `audit-artifacts/api-matrix.md`.
