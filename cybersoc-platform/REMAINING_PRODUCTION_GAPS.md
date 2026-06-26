# Remaining Production Gaps

Critical:

- Rotate all default/development credentials, including Wazuh and local admin credentials.
- Configure GeoIP MMDB and backend geolocation dependency if map plotting is required.
- Close/resolve incidents with completion timestamps and SLA due dates before MTTR and SLA attainment can become non-null.

High:

- Rationalize duplicate/orphan containers and document the single active frontend/API path.
- Review persisted incident/alert provenance and clean old lab/test records through an approved retention process.
- Address npm audit findings: 13 vulnerabilities total, 7 high, 0 critical. High-severity packages reported by `npm audit --json`: `flatted`, `glob`, `minimatch`, `picomatch`, `rollup`, `vite`, `ws`.

Medium:

- Add stable aria labels/test ids for complex card/table buttons.
- Add a root `npm test` script or document frontend test strategy explicitly.
- Consider a controlled test tenant for destructive workflow button testing.
- Host reports a pending kernel upgrade; reboot scheduling is outside app scope but should be tracked operationally.

Operational follow-up:

- Schedule `scripts/sync_wazuh_threat_events.sh` from cron/systemd timer or an approved job runner if `threat_events` should stay populated continuously from Wazuh Indexer. The script only imports real Wazuh alert documents; it does not synthesize telemetry.

Verification:

```bash
docker compose -f docker-compose.production.yml config
docker compose -f docker-compose.production.yml ps
npm run build
npm run lint
cd backend && npm test
bash scripts/e2e_api_audit.sh
npx playwright test tests/e2e/full_app_audit.spec.ts --reporter=list
```

Resolved in the latest follow-up:

- Fixed Asset Management `/api/assets/summary` 404.
- Fixed DET-012 AD account lockout SQL grouping.
- Fixed backend logger crash on circular metadata that caused transient HTTPS login 502s.
- Fixed Wazuh Manager background poller TLS handling for the Docker lab self-signed certificate.
- Added `POST /api/soc/admin/sync-wazuh-threat-events` and `scripts/sync_wazuh_threat_events.sh` to persist real Wazuh Indexer alert documents into `postgres.threat_events`.
- Ran the Wazuh sync successfully: `threat_events=500`, `parsed=500`, `normalized=500`, latest event `2026-06-20T18:39:11.794Z`.
- Parser Quality now reports score `90` from real persisted Wazuh telemetry.
- Data Quality now reports score `100` from real persisted Wazuh telemetry.
- Final API matrix: 32/32 passed.
- Final browser audit: 41 pages, 196 buttons inventoried, 0 console errors, 0 issues.
