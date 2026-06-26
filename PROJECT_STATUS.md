# CyberSOC — Project Status

An honest, per-area snapshot of what is actually implemented in the root application
(`src/` + `backend/`) versus what is aspirational. This is intended to prevent the docs
from overstating maturity. Last reviewed: Phase 0 consolidation.

Legend: ✅ working · 🟡 partial / UI-only · 🔴 not implemented (placeholder/stub)

## Platform foundations

| Area | Status | Notes |
|---|---|---|
| React shell + lazy modules | ✅ | `src/App.tsx`, client-side routing via `ModuleId` |
| Single API client | ✅ | `src/services/api.ts`, JWT in HttpOnly cookie (no localStorage token), CSRF header, response normalization |
| Cookie auth + CSRF + `/health` | ✅ | JWT delivered via HttpOnly/SameSite cookie; CSRF double-submit on state changes; Bearer fallback (transitional). All routes except `/api/auth` and `/health` require auth |
| RBAC on every route | ✅ | `middleware/rbac.js` mounts `authorize()` per route group; reads open, writes→operators, admin actions→admin. See [`RBAC.md`](RBAC.md) |
| Fail-fast secret validation | ✅ | `config/validateEnv.js` refuses to boot on missing/placeholder secrets; see [`SECRETS_MANAGEMENT.md`](SECRETS_MANAGEMENT.md) |
| PostgreSQL via Knex | ✅ | Migrations in `backend/src/migrations/`; dev seed in `backend/src/seeds/` |
| Redis | ✅ | Caching / live features |
| Socket.IO live updates | ✅ | Emits correlated alerts, playbook events, etc. |
| CRUD across modules | ✅ | Routes back the alerts/incidents/assets/users/etc. modules |

## Detection & response

| Area | Status | Notes |
|---|---|---|
| Correlation engine | 🟡 | `ThreatDetectionService` scans recent events and raises correlated alerts on simple rules (brute force, port scan, lateral movement, exfiltration) |
| Anomaly "ML" | 🔴→🟡 | A **statistical variance heuristic**, not ML. Honestly named `calculateHeuristicAnomalyScore` / `initializeHeuristics`. TODO Phase 5: real UEBA/ML |
| SOAR playbook engine | 🔴 | `PlaybookService.executePlaybook` is a **guarded no-op**: it records the execution row as `skipped` and logs a warning. No steps run. TODO Phase 1 |

## Integrations

| Area | Status | Notes |
|---|---|---|
| Integration framework | 🟡 | One generic HTTP poller (`IntegrationService.pollGenericApi`) keyed by a stored `type` string |
| 35 "supported" vendor connectors | 🔴 | The checkmarks in `INTEGRATION_GUIDE.md` are configurable targets, not engineered/tested per-vendor connectors |
| Syslog ingestion | 🟡 | `SyslogService` listens for syslog; generic, not vendor-specific |

## Compliance / GRC

| Area | Status | Notes |
|---|---|---|
| Frameworks & controls CRUD | ✅ | `POST /api/compliance/frameworks` and `/controls` (now wired in the UI) |
| GRC dashboard / assessment | 🟡 | Reads evidence/controls; "Run assessment" recomputes from stored evidence |
| Wazuh-backed evidence | 🟡 | Present where a Wazuh backend is reachable; degrades gracefully otherwise |

## Create flows wired in Phase 0

`UserManagement` (users), `ThreatHunting` (hunts), `ZeroTrust` (policies), `Reports`
(templates), and `ComplianceCenter` (frameworks + controls) now call their existing
backend endpoints from real forms with loading/error handling and list refresh. Report
**rendering** remains out of scope (a later phase).

## Known repository concerns (see CONSOLIDATION_PLAN.md)

- Multiple parallel app trees coexist (`src/`+`backend/` vs the larger `cybersoc-platform/`
  superset and several prototype/experiment frontends). Consolidation is gated on owner
  approval.
- Large volumes of machine-generated artifacts (daily reports, containment exports, built
  UI bundles) are tracked in git and should move to a `.gitignore` + archive.

---

This file is the source of truth for "is X real yet?". When a placeholder becomes real,
update the row here and remove the corresponding caveat from the relevant guide.
