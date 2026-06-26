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

---

## Building and testing

```bash
# Frontend (repo root)
npm run build      # tsc -b + vite build
npm run lint       # ESLint

# Backend
cd backend
npm test           # Jest + Supertest
npm run migrate    # knex migrate:latest
```

---

## Documentation

- [`PROJECT_STATUS.md`](PROJECT_STATUS.md) — honest, per-area implementation status
- [`ARCHITECTURE.md`](ARCHITECTURE.md) — current architecture and data flow
- [`QUICK_START.md`](QUICK_START.md) — fast bring-up
- [`FRESH_VM_DEPLOYMENT.md`](FRESH_VM_DEPLOYMENT.md) — supported local-Postgres deployment path
- [`DEPLOYMENT_GUIDE.md`](DEPLOYMENT_GUIDE.md) — fuller deployment notes
- [`API_DOCUMENTATION.md`](API_DOCUMENTATION.md) — REST/WebSocket API reference
- [`INTEGRATION_GUIDE.md`](INTEGRATION_GUIDE.md) — integration configuration

The older guides now carry an "Implementation status" note at the top where their claims
run ahead of the code — read those notes alongside the documents.
