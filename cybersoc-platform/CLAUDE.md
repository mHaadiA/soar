# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

CyberSOC is a full-stack Security Operations Center (SOC) platform — a SIEM/SOAR system with modules for alerts, incidents, threat hunting, digital forensics, asset management, compliance, honeypots, cloud security, and integrations.

- **Frontend**: React 19 + TypeScript + Vite, styled with Tailwind CSS. All modules are lazy-loaded.
- **Backend**: Express.js (CommonJS) with PostgreSQL (via Knex), Redis, and Socket.IO for real-time updates.
- **Infrastructure**: Docker Compose stack (`docker-compose.production.yml`) that also includes Wazuh, MISP, TheHive, Cassandra, Elasticsearch, Cortex, and Grafana.

## Commands

### Frontend (root)
```bash
npm run dev       # Vite dev server (port 5173)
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

Run a single test file:
```bash
cd backend && npx jest src/routes/alerts.test.js
```

### Docker (full stack)
```bash
docker compose -f docker-compose.production.yml up -d --build
docker ps
```

## Architecture

### Frontend (`src/`)

`App.tsx` is the shell. It owns global state: authenticated user, active module, the slide-in drawer, and `autonomyMode` (`observe` / `assist` / `containment`). All module components receive a uniform `ShellProps` interface from `src/types/index.ts`.

Routing is client-side only — no React Router. `ModuleId` (a union type in `src/types/index.ts`) is the key; `App.tsx` maps URL paths to `ModuleId` values via a `pathToModule` record, then switches on it to render the appropriate lazy component. The right-context drawer is also rendered by `App.tsx`.

- `src/services/api.ts` — single API client. All backend calls go through here. Auth tokens are stored in `localStorage` (`cybersoc_token` / `cybersoc_user`). Base URL defaults to `/api`, overridden by `VITE_API_URL`.
- `src/types/index.ts` — all shared TypeScript types. Add types here; never duplicate them in component files.
- `src/lib/theme-manager.ts` — theme persistence (separate from Supabase).
- `src/lib/supabase.ts` — optional Supabase client (only used if `VITE_SUPABASE_URL` is set).

The `SocEnvelope<T>` type wraps SOC API responses: `{ success, generatedAt, freshness, dataFreshness, sourceViews, warnings, data }`. Most `/api/soc/*` endpoints return this shape.

### Backend (`backend/src/`)

`server.js` wires middleware → routes → services → Socket.IO. All routes except `/api/auth`, `/api/account`, and `/api/soc` require JWT Bearer auth (`middleware/auth.js`). `/api/soc` uses optional auth (`attachUserIfPresent`).

`backend/src/services/dataStore.js` is the data access layer used by most routes. It provides `listRows(table, ...)` and `findRow(table, id, ...)` helpers that query Postgres via Knex and surface the data `source` field in responses.

Background services start at boot:
- `ThreatDetectionService` — polls for threats and emits WebSocket events
- `IntegrationService` — polls external integrations
- `PlaybookService` — executes SOAR playbook automations
- `RealTimeService` — general live-update emitter
- `SyslogService` — listens for incoming syslog messages (disabled in test runtime)
- `VulnerabilityBaselineService` — computes asset baseline deviations (disabled in test runtime)

Database: PostgreSQL via Knex. Use `DATABASE_URL` env var or individual `DB_HOST/PORT/USER/PASSWORD/NAME` vars. Migrations live in `backend/src/migrations/`. Run `npm run migrate` inside `backend/` before first start.

`DEMO_MODE=true` (the default in `.env.example`) lets the backend start without a real database — useful for UI development.

### Coding Conventions

- Frontend: TypeScript + React functional components. Component filenames in `PascalCase` (`Dashboard.tsx`); service/helper modules in `camelCase` (`api.ts`). Follow existing Tailwind utility patterns.
- Backend: CommonJS JavaScript throughout. Route files handle HTTP concerns only; integration logic belongs in `backend/src/services/`.

## Key Environment Variables

Copy `.env.example` to `.env` and set:
- `JWT_SECRET` — required for auth and the `/health` check
- `DATABASE_URL` — Postgres connection string (leave blank to use `DEMO_MODE=true`)
- `REDIS_URL` — defaults to `redis://redis:6379`
- `FRONTEND_URL` — CORS origin for the backend (e.g. `http://localhost:5173`)
- `VITE_API_URL` — API base URL seen by the browser (default `/api`)

## Testing

Backend tests use Jest + Supertest (`*.test.js`). The test script sets `BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true BROWSERSLIST_IGNORE_OLD_DATA=true` to suppress browserslist warnings.

Frontend has no test runner. Verify frontend changes with `npm run build` and `npm run lint`.
