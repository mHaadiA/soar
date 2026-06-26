# Brutally Honest E2E Audit Report

Generated: 2026-06-20

## Executive Summary

Verdict: **not production ready**.

SOC demo readiness: **demo ready with caveats**. The main command center now loads through `http://127.0.0.1/` and `https://127.0.0.1/`, authenticates, renders all 41 sidebar modules, and returns JSON for the audited API contract.

Real-data readiness: **partially real-data ready**. Wazuh Manager, Wazuh Indexer, PostgreSQL, syslog listener, Prometheus, RabbitMQ-adjacent health, Redis, TheHive, MISP, Cortex, and integration status are wired through live checks where implemented. Several modules still have truthful null/empty states because required telemetry does not exist yet.

## Backup

Backup created before edits:

`./backups/e2e_brutal_audit_fix_20260620_093751`

## What Was Fixed

- Active architecture confirmed: production nginx in `cybersoc-platform-frontend-1` proxies `/api/...` to `cybersoc-platform-backend-1` on `backend:3001`. The standalone `cybersoc-command-center-api`, `cybersoc-platform-api-shim-1`, `cybersoc-wazuh-live-api`, and `cybersoc-siem-soar-wazuh-ui` containers are still running but are not the primary `/api` path for port 80/443.
- Added a reusable API audit script: `scripts/e2e_api_audit.sh`.
- Added an authenticated Playwright audit harness: `tests/e2e/full_app_audit.spec.ts`.
- Added scoped Playwright config: `playwright.config.ts`.
- Installed `@playwright/test` and Playwright Chromium runtime for local browser validation.
- Added stable platform-contract JSON aliases for:
  - `GET /api/incidents`
  - `GET /api/cases`
  - `GET /api/investigations`
  - `GET /api/log-sources`
  - `GET /api/parser-quality`
  - `GET /api/data-quality`
- Repaired local admin credential drift by resetting the admin database hash from the configured `INITIAL_ADMIN_PASSWORD` value. This is a real state change and must be followed by credential rotation.
- Confirmed the earlier SOC Performance, Digital Twin, Attack Map, Alerts, Wazuh, asset deployment, and workflow fixes are live in the rebuilt backend/frontend.
- Added `POST /api/soc/admin/sync-wazuh-threat-events` and `scripts/sync_wazuh_threat_events.sh` to persist real Wazuh Indexer alert documents into `postgres.threat_events`.
- Ran the sync successfully after redeploy: 500 real Wazuh alerts present in `threat_events`, all parsed and normalized, latest event `2026-06-20T18:39:11.794Z`.
- Parser Quality and Data Quality no longer depend on empty placeholders; they now compute from the Wazuh-backed `threat_events` records.

Primary files changed in this pass:

- `backend/src/routes/platformContract.js`
- `scripts/e2e_api_audit.sh`
- `scripts/sync_wazuh_threat_events.sh`
- `tests/e2e/full_app_audit.spec.ts`
- `playwright.config.ts`
- `package.json`
- `package-lock.json`
- report files listed in this audit set

## Evidence

- API audit: `audit-artifacts/api-matrix.json`, `audit-artifacts/api-matrix.md`
- Browser audit: `audit-artifacts/e2e-summary.json`
- Route/action matrix: `audit-artifacts/ui-route-action-matrix.md`
- Screenshots: `audit-artifacts/screenshots/`
- Playwright trace/video on failed intermediate runs: `audit-artifacts/playwright-results/`

Final audit results:

- API endpoints tested: 32
- API endpoints passed: 32
- Sidebar modules rendered: 41, including Mission Control, Command Dashboard, SOC Performance, Digital Twin, Global Attack Map, Alerts, Incidents, Investigation, Log Sources, Integrations, Parser Quality, Data Quality, Wazuh Endpoint, Asset Management, SOAR, Compliance, Reports, Users/RBAC, and Settings.
- Main-content buttons inventoried: 196
- Browser audit issues: 0 hard failures
- Browser console warnings/errors: 0

## Critical Blockers

1. **Not production ready while default/development credentials exist.**
   Wazuh defaults and the local initial admin credential are development-only. Rotate all defaults before production.

2. **GeoIP is not configured.**
   `/api/soc/geolocation/status` truthfully reports no MMDB and no `geoip2` package. Attack map plotting is disabled until this is configured.

3. **MTTR and SLA attainment are not calculable yet.**
   `/api/soc/performance` now calculates MTTD, MTTA, and SLA breach count from real persisted timestamps. MTTR and SLA attainment remain null because there are no resolved/closed incidents with completion timestamps and SLA due dates.

4. **Dependency/security debt remains.**
   `npm audit --json` reports 13 vulnerabilities total: 1 low, 5 moderate, 7 high, 0 critical. High-severity packages include `flatted`, `glob`, `minimatch`, `picomatch`, `rollup`, `vite`, and `ws`. I did not run `npm audit fix` because that can introduce broad dependency churn and should be reviewed deliberately.

5. **Wazuh-to-`threat_events` sync is not yet scheduled.**
   The normalized event store is now populated from real Wazuh alerts, but freshness will age unless `scripts/sync_wazuh_threat_events.sh` is run by an approved scheduler or job runner.

## High-Severity Findings

- Credential drift existed: `.env` admin password did not authenticate until repaired.
- Docker Compose default command without `-f docker-compose.production.yml` fails with `no configuration file provided`.
- Orphan/overlapping containers still exist: `cybersoc-command-center-api`, `cybersoc-platform-api-shim-1`, `cybersoc-wazuh-live-api`, and `cybersoc-siem-soar-wazuh-ui`. The active `/api` proxy goes to `backend:3001`, but the duplicate containers are operational risk.
- AD account lockout detector SQL grouping was fixed in `promote-identity-alerts.sh`; no repeat grouping error was observed after the final rebuild window.
- Mission Control shows very high open incident count from persisted records. I did not delete or fabricate data; this needs operator review.
- A backend logger crash caused transient HTTPS login 502s during one intermediate browser run. The logger now safely serializes circular metadata and redacts secret-like fields; final browser audit shows 0 console errors and 0 issues.
- Background Wazuh integration polling was logging `DEPTH_ZERO_SELF_SIGNED_CERT` despite lab SSL settings. The integration poller now honors explicit `verify_ssl: false` and `WAZUH_API_VERIFY_SSL=false` for the Wazuh Manager endpoint.

## Validation Commands Run

- `docker compose -f docker-compose.production.yml config`
- `docker compose -f docker-compose.production.yml up -d --build`
- `docker compose -f docker-compose.production.yml ps`
- `npm run build`
- `npm run lint`
- `cd backend && npm test`
- `npm audit --json`
- `bash scripts/e2e_api_audit.sh`
- `bash scripts/sync_wazuh_threat_events.sh`
- `npx playwright test tests/e2e/full_app_audit.spec.ts --reporter=list`
- Wazuh auth inside backend returned a JWT prefix.

Final artifact state:

- `audit-artifacts/api-matrix.json`: 32/32 passed.
- `audit-artifacts/e2e-summary.json`: 41 pages tested, 196 buttons recorded, 0 console errors, 0 issues.
- `audit-artifacts/console-errors.json`: empty.

Commands to reproduce after reboot:

```bash
cd ~/cybersoc-platform
docker compose -f docker-compose.production.yml ps
bash scripts/sync_wazuh_threat_events.sh
bash scripts/e2e_api_audit.sh
E2E_EMAIL="$(grep '^INITIAL_ADMIN_EMAIL=' .env | cut -d= -f2-)" \
E2E_PASSWORD="$(grep '^INITIAL_ADMIN_PASSWORD=' .env | cut -d= -f2-)" \
npx playwright test tests/e2e/full_app_audit.spec.ts --reporter=list
```

## Final Recommendation

Keep this as a lab/demo SOC until the remaining production gaps are closed: rotate credentials, configure GeoIP, schedule the Wazuh-to-`threat_events` sync, rationalize duplicate containers, resolve npm vulnerabilities, review old persisted incident provenance, and run destructive/action workflow tests in a controlled test tenant.
