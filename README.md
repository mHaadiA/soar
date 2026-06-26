# CyberSOC

CyberSOC is a full-stack **Security Operations Center (SOC) platform** — a SIEM/SOAR
system with modules for alerts, incidents, threat hunting, digital forensics, asset
management, compliance (GRC), honeypots, cloud security, zero trust, and integrations.

- **Frontend** — React 19 + TypeScript + Vite, styled with Tailwind CSS. A single-shell
  app (`src/App.tsx`) with lazy-loaded modules and a single API client
  (`src/services/api.ts`).
- **Backend** — Express.js (CommonJS) with PostgreSQL (via Knex), Redis, and Socket.IO
  for real-time updates. Background services poll for threats, run integrations, and
  emit live events.
- **Infrastructure** — a Docker Compose stack (`docker-compose.production.yml`) that also
  bundles Postgres, Redis, and optional security tooling (Wazuh, MISP, TheHive, Cortex,
  Elasticsearch, Grafana).

> **Implementation status — please read.** CyberSOC is an early-stage prototype. The UI,
> the REST/CRUD layer, JWT auth, and WebSocket live-updates are functional, but several
> advertised capabilities are **not yet implemented**:
> - The **SOAR playbook engine is a stub** — critical-alert automation records an execution
>   row and marks it `skipped`; no playbook steps run.
> - **Integrations** run through a single generic HTTP poller, not 35 productized vendor
>   connectors.
> - **"ML" anomaly detection** is a simple statistical (variance) heuristic, not a model.
>
> See [`PROJECT_STATUS.md`](PROJECT_STATUS.md) for the honest, per-area breakdown.

---

## Architecture overview

See [`ARCHITECTURE.md`](ARCHITECTURE.md) for the full picture. In short:

```
Browser ──> src/App.tsx (shell, lazy modules)
               │
               └─ src/services/api.ts ──HTTP/JWT──> backend/src/server.js
                                                       ├─ routes/*   (Express)
                                                       ├─ services/* (background pollers)
                                                       ├─ PostgreSQL (Knex) ── migrations
                                                       ├─ Redis
                                                       └─ Socket.IO ──WS──> Browser
```

All shared TypeScript types live in `src/types/index.ts`; all backend calls go through
`src/services/api.ts`.

---

## Prerequisites

- **Node.js 20+** and npm
- **PostgreSQL 15+** (required — there is no demo/in-memory datastore)
- **Redis** (recommended; used for caching / live features)
- Optional: Docker + Docker Compose to run the full stack

---

## Local development

### 1. Backend

```bash
cd backend
cp ../.env.example .env        # then edit .env (see "Environment variables" below)
npm install
npm run migrate                # create the schema (Postgres must be reachable)
npm run seed                   # optional: load sample roles/assets/alerts
npm run dev                    # nodemon on http://localhost:3001
```

### 2. Frontend

```bash
# from the repo root
npm install
npm run dev                    # Vite dev server on http://localhost:5173
```

The frontend talks to the backend via `VITE_API_URL` (default `/api`). For local dev
against the backend on port 3001, set `VITE_API_URL=http://localhost:3001/api` (or proxy
`/api` to it).

### 3. Full stack with Docker

```bash
docker compose -f docker-compose.production.yml up -d --build
docker ps                      # verify running containers
```

The compose file bundles Postgres and Redis and builds `DATABASE_URL` from the
`POSTGRES_*` variables.

---

## Environment variables

Copy `.env.example` to `.env`. Key variables:

| Variable | Purpose |
|---|---|
| `JWT_SECRET` | Required — auth + the `/health` check depend on it |
| `DATABASE_URL` | Postgres connection string (or set the discrete `DB_HOST/PORT/USER/PASSWORD/NAME`) |
| `POSTGRES_DB` / `POSTGRES_USER` / `POSTGRES_PASSWORD` | Used by `docker-compose.production.yml` to provision Postgres and build `DATABASE_URL` |
| `REDIS_URL` | Defaults to `redis://redis:6379` |
| `FRONTEND_URL` | CORS origin for the backend (e.g. `http://localhost:5173`) |
| `VITE_API_URL` | API base URL seen by the browser (default `/api`) |
| `VITE_SUPABASE_URL` / `VITE_SUPABASE_ANON_KEY` | Optional, frontend-only Supabase client (disabled by default). The backend never uses Supabase. |
| `LOG_LEVEL` | Backend log level (default `info`); logs are structured JSON in production |
| `METRICS_TOKEN` | Optional bearer token to protect `GET /metrics` (else rely on network restriction) |
| `SENTRY_DSN` / `VITE_SENTRY_DSN` | Optional error tracking (backend / frontend); no-op when unset |

See [`SECRETS_MANAGEMENT.md`](SECRETS_MANAGEMENT.md) for the full secret inventory, rotation, and the fail-fast startup validation.

---

## Testing, CI & coverage

### Frontend (repo root)

```bash
npm run lint           # ESLint (scoped to src/)
npm run typecheck      # tsc -b
npm test               # Vitest (unit + component, jsdom)
npm run test:coverage  # Vitest with v8 coverage + enforced thresholds
npm run build          # tsc -b + vite build
npm run ci             # lint + typecheck + coverage + build (mirrors CI)
```

Coverage (v8) is enforced over the tested modules (`src/services`, `src/observability`,
`ErrorBoundary`, and the covered feature modules). Current floors — raise over time — are
**lines 45% · statements 40% · functions 33% · branches 25%**, configured in
`vitest.config.ts`.

### Backend (`backend/`)

```bash
npm test                  # unit tests (mocked DB/Redis) — fast, no services required
npm run test:integration  # integration tests against a REAL Postgres (+ Redis)
npm run test:all          # both
```

Unit and integration are separate Jest projects (`jest --selectProjects`). The integration
suite runs migrations and exercises real query paths — auth login (bcrypt + JWT + cookie),
the incident lifecycle, asset create/scan, integration create/test/delete, and the RBAC
matrix. It needs a disposable Postgres and Redis:

```bash
docker run -d --name soc-pg -e POSTGRES_USER=cybersoc -e POSTGRES_PASSWORD=cybersoc \
  -e POSTGRES_DB=cybersoc_test -p 5432:5432 postgres:15-alpine
docker run -d --name soc-redis -p 6379:6379 redis:7-alpine

cd backend
DATABASE_URL=postgresql://cybersoc:cybersoc@localhost:5432/cybersoc_test \
  REDIS_URL=redis://localhost:6379 npm run test:integration
```

The defaults in `jest.integration.env.js` already match those values, so on a clean machine
`npm run test:integration` works once the two containers are up.

### Continuous integration

GitHub Actions runs on every PR and push to `main` (`.github/workflows/`):

- **frontend** — install (cached), lint, typecheck, Vitest + coverage gate, build.
- **backend** — install (cached), migrate, unit tests, then integration tests against
  Postgres 15 + Redis 7 service containers.
- **docker** — build the frontend and backend images (no push) to catch Dockerfile breakage.

CI fails on any lint, type, test, or coverage-threshold error.

---

## Observability

- **Metrics** — `GET /metrics` (backend) exposes Prometheus metrics: default Node/process
  metrics plus app metrics — `http_request_duration_seconds` and the
  `cybersoc_events_ingested_total` / `cybersoc_correlated_alerts_total` /
  `cybersoc_playbook_executions_total` counters. It is served outside `/api` (not
  rate-limited); set `METRICS_TOKEN` to require a bearer token, otherwise rely on the
  `127.0.0.1` port binding in the production compose.
- **Health checks** — the backend `GET /health` is the **source of truth**: it checks
  Postgres, Redis, and JWT config and returns **503 when degraded** (200 when healthy), so
  orchestration (compose/k8s) should probe it. The frontend nginx `/health` returns a
  static string — it is only a liveness probe for the web container and does **not** reflect
  backend or database health.
- **Logs** — Winston emits structured JSON in production and tags every line with a
  per-request correlation id (`requestId`, also returned as the `X-Request-Id` header).
- **Error tracking** — Sentry is wired behind an env flag and is a no-op when unset: set
  `VITE_SENTRY_DSN` (frontend) and `SENTRY_DSN` (backend — also `npm install @sentry/node`
  to enable the optional backend dependency).

---

## Documentation

- [`PROJECT_STATUS.md`](PROJECT_STATUS.md) — honest, per-area implementation status
- [`ARCHITECTURE.md`](ARCHITECTURE.md) — current architecture and data flow
- [`RBAC.md`](RBAC.md) — role model and the per-route permission matrix
- [`SECRETS_MANAGEMENT.md`](SECRETS_MANAGEMENT.md) — secrets, rotation, and fail-fast validation
- [`QUICK_START.md`](QUICK_START.md) — fast bring-up
- [`FRESH_VM_DEPLOYMENT.md`](FRESH_VM_DEPLOYMENT.md) — supported local-Postgres deployment path
- [`DEPLOYMENT_GUIDE.md`](DEPLOYMENT_GUIDE.md) — fuller deployment notes
- [`API_DOCUMENTATION.md`](API_DOCUMENTATION.md) — REST/WebSocket API reference
- [`INTEGRATION_GUIDE.md`](INTEGRATION_GUIDE.md) — integration configuration

The older guides now carry an "Implementation status" note at the top where their claims
run ahead of the code — read those notes alongside the documents.
