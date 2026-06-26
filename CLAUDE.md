# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

CyberSOC is a full-stack Security Operations Center (SOC) platform. It is a SIEM/SOAR system with modules for alerts, incidents, threat hunting, digital forensics, asset management, compliance, honeypots, cloud security, and integrations.

- **Frontend**: React 19 + TypeScript + Vite, styled with Tailwind CSS. All modules are lazy-loaded.
- **Backend**: Express.js (CommonJS) with PostgreSQL (via Knex), Redis, and Socket.IO for real-time updates.
- **Infrastructure**: Docker Compose stack (`docker-compose.production.yml`) that also includes Wazuh, MISP, TheHive, Cassandra, Elasticsearch, Cortex, and Grafana.

## Commands

### Frontend (root)
```bash
npm run dev       # Vite dev server (port 5173 by default)
npm run build     # Type-check + build into dist/
npm run lint      # ESLint
npm run preview   # Serve the built dist/ locally
```

### Backend
```bash
cd backend
npm run dev       # nodemon (auto-restart on changes)
npm start         # production start
npm test          # Jest + Supertest
npm run migrate   # knex migrate:latest
npm run seed      # knex seed:run
```

### Docker (full stack)
```bash
docker compose -f docker-compose.production.yml up -d --build
docker ps         # verify running containers
```

## Architecture

### Frontend (`src/`)

`App.tsx` is the shell. It owns global state: authenticated user, active module, the slide-in drawer, and autonomy mode (`observe` / `assist` / `containment`). All module components receive a uniform `ShellProps` interface defined in `src/types/index.ts`.

Routing is client-side only — no React Router. `ModuleId` is a union type; `App.tsx` switches on it and renders the appropriate lazy component. The command palette (Ctrl+K) and the detail drawer are also rendered by `App.tsx`.

- `src/services/api.ts` — single API client. All backend calls go through here. Auth tokens are stored in `localStorage` (`cybersoc_token` / `cybersoc_user`). The base URL defaults to `/api` and is overridden by `VITE_API_URL`.
- `src/lib/supabase.ts` — optional Supabase client (only used if `VITE_SUPABASE_URL` is set).
- `src/types/index.ts` — all shared TypeScript types. Add types here; never duplicate them in component files.

### Backend (`backend/src/`)

`server.js` wires middleware → routes → services → Socket.IO. All routes except `/api/auth` and `/health` require JWT auth (`middleware/auth.js`).

Background services start at boot:
- `ThreatDetectionService` — polls for threats and emits WebSocket events
- `IntegrationService` — polls external integrations
- `PlaybookService` — SOAR playbook runner (currently a guarded no-op stub that records executions as `skipped`; real engine is TODO Phase 1)
- `RealTimeService` — general live-update emitter
- `SyslogService` — listens for incoming syslog messages
- `VulnerabilityBaselineService` — computes asset baseline deviations

Database: PostgreSQL is **required** — the backend stores all data in Postgres via Knex; there is no in-memory/demo datastore. Use the `DATABASE_URL` env var or the individual `DB_HOST/PORT/USER/PASSWORD/NAME` vars. Migrations live in `backend/src/migrations/`; run `npm run migrate` inside `backend/` before first start. An idempotent dev seed lives in `backend/src/seeds/` — run `npm run seed` after migrating to load sample roles/assets/alerts.

If Postgres is unreachable the process still boots, but the connection check logs a warning, `/health` reports `degraded`, and every authenticated route fails at query time — so a working database is effectively mandatory.

## Key Environment Variables

Copy `.env.example` to `.env` and set:
- `JWT_SECRET` — required for auth to pass the `/health` check
- `DATABASE_URL` — Postgres connection string (required; or set the discrete `DB_HOST/PORT/USER/PASSWORD/NAME` vars instead)
- `REDIS_URL` — defaults to `redis://redis:6379`
- `FRONTEND_URL` — CORS origin for the backend (e.g. `http://localhost:5173`)
- `VITE_API_URL` — API base URL seen by the browser (default `/api`)

## Testing

Backend tests use Jest + Supertest (`*.test.js`). Run a single test file:
```bash
cd backend && npx jest src/routes/alerts.test.js
```

Frontend has no test runner. Verify frontend changes with `npm run build` and `npm run lint`.
