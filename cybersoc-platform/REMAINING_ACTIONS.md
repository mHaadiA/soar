# Remaining Actions

Generated: 2026-06-19 01:38 UTC

## Configuration Required

- Rotate default Wazuh credentials before production.
- Rotate Wazuh Indexer `admin` credentials before production.
- Rotate RabbitMQ, Grafana, PostgreSQL, Redis, and any lab/default passwords before production.
- Replace lab-generated frontend TLS certificate with a valid certificate.
- Configure a trusted Wazuh CA and set `WAZUH_API_VERIFY_SSL=true` for production.
- Configure `GEOIP_MMDB` or mount MaxMind GeoLite2 City at one of:
  - `/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb`
  - `/usr/share/GeoIP/GeoLite2-City.mmdb`
- Install/configure `geoip2` if attack-map geolocation is required.

## Unavailable Live Services

- None in the current integration registry. `GET /api/integrations/status` reports 16 total, 16 connected, 0 degraded, and 0 unavailable.
- GeoIP remains truthfully `not_configured` because no licensed MMDB is mounted and `geoip2` is not installed.

## Product Follow-Up

- Wire the existing UI modules more deeply into the new contract endpoints where any module still uses older service wrappers.
- Keep the Playwright browser audit in CI or a scheduled validation job; local Playwright validation is now available and passing.
- Add automated API contract tests for all new `/api/wazuh/*`, `/api/soc/*`, and `/api/assets/*/deploy-agent` routes.
- Add persisted audit log tables for integration registration and deployment command generation if the current audit schema is insufficient.
- Add production RBAC enforcement for admin registration routes beyond localhost bootstrap behavior.

## Known Validation Caveats

- `npm run lint` now passes after excluding inactive/prototype trees from the active ESLint target.
- Geolocation is truthfully `not_configured` until a licensed MMDB is mounted.
- Operational KPIs such as MTTD, MTTA, and SLA breach count are now calculated where persisted timestamps exist. MTTR, SLA attainment, and false-positive rate remain unavailable where closure/disposition records are missing.
- The running MISP DB uses a CPU-compatible MySQL 5.7 container and the repo compose profile now pins `mysql:5.7`; do not reintroduce `mysql:8.0` on this host unless the CPU supports x86-64-v2.
