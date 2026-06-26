# CyberSOC Architecture

This document describes the **current, as-built** architecture of the root CyberSOC
application (`src/` + `backend/`). For an honest view of which features are real vs.
placeholder, see [`PROJECT_STATUS.md`](PROJECT_STATUS.md).

---

## High-level shape

```
┌─────────────────────────────────────────────────────────────────────┐
│ Browser                                                             │
│  React 19 SPA (Vite)                                                │
│   src/App.tsx ── shell: auth user, active module, drawer, autonomy  │
│      │  lazy-loads one module component per ModuleId                │
│      └─ src/services/api.ts ── the only HTTP client                 │
└───────────────┬──────────────────────────────────┬─────────────────┘
                │ REST (JWT cookie)                 │ Socket.IO (WS)
                ▼                                   ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Backend (Express, CommonJS) — backend/src/server.js                 │
│   middleware (auth, helmet, cors, rate-limit) → routes → services   │
│                                                                     │
│   routes/*.js     CRUD + actions per module                         │
│   services/*.js   background pollers + emitters (see below)         │
│                                                                     │
│   PostgreSQL (Knex)   Redis            Socket.IO server             │
└──────┬───────────────────┬───────────────────┬─────────────────────┘
       │                   │                   │
   migrations/         cache / live        live events to browser
   seeds/              features
```

---

## Frontend (`src/`)

- **`App.tsx`** is the application shell. It owns global state: the authenticated user,
  the active module, the slide-in detail drawer, and the autonomy mode
  (`observe` / `assist` / `containment`). Every module receives a uniform `ShellProps`
  interface (`src/types/index.ts`).
- **Routing is client-side only** — there is no React Router. `ModuleId` is a string union;
  `App.tsx` switches on it and renders the matching **lazy-loaded** module component. The
  command palette (Ctrl+K) and the detail drawer are also rendered by `App.tsx`.
- **`src/services/api.ts`** is the single API client. Every backend call goes through it.
  Auth travels in an **HttpOnly cookie** (requests use `credentials: 'include'`); the JWT
  is never stored in `localStorage`. For state-changing requests it attaches the
  `X-CSRF-Token` header read from the readable `csrf_token` cookie (double-submit CSRF).
  It normalizes each response into the typed shape declared in `src/types/index.ts`
  (tolerating both camelCase and snake_case keys via a `field(row, 'camel', 'snake')`
  helper), and surfaces auth expiry (401 → clears local state, throws). `restoreSession()`
  bootstraps from the cookie (`GET /api/auth/me`) and migrates any legacy localStorage
  token. The base URL defaults to `/api` and is overridden by `VITE_API_URL`.
- **`src/types/index.ts`** holds all shared types. Add types here; never duplicate them in
  component files.
- **`src/lib/supabase.ts`** is an optional, frontend-only Supabase client. It is inert
  unless `VITE_SUPABASE_URL` is set (it returns a no-op client otherwise). The backend
  does not use Supabase.
- **Module components** (`src/components/Modules/*`) are largely self-contained: each
  fetches its data through `api.ts`, renders it, and (where wired) opens a `FormModal`
  to create records. `FormModal.tsx` provides the shared modal + field primitives.

## Backend (`backend/src/`)

- **`server.js`** wires middleware → routes → services → Socket.IO. All routes except
  `/api/auth` and `/health` require JWT auth (`middleware/auth.js`, reading the cookie or a
  Bearer fallback) **and** a role check (`middleware/rbac.js`). Routes are mounted under
  `/api/<module>` (e.g. `/api/users`, `/api/threat-hunting`, `/api/compliance`) as
  `requireAuth → rbac(policy) → router`. See **[`RBAC.md`](RBAC.md)** for the role model
  and the full read/write/admin permission matrix. CSRF protection (`middleware/csrf.js`)
  guards cookie-authenticated state changes; the backend also runs `validateEnv()` at
  startup and refuses to boot on missing/placeholder secrets (see
  [`SECRETS_MANAGEMENT.md`](SECRETS_MANAGEMENT.md)).
- **Routes** (`routes/*.js`) are thin Express handlers doing CRUD and module actions
  directly against Postgres via Knex.
- **Background services** start at boot:
  - `ThreatDetectionService` — correlation engine; periodically scans recent events,
    raises correlated alerts, and (for critical alerts) triggers the playbook path. Also
    holds a small statistical anomaly **heuristic** (variance-based, not ML).
  - `IntegrationService` — polls configured integrations via a single generic HTTP poller.
  - `PlaybookService` — SOAR playbook runner. **Currently a guarded no-op stub**: it
    records the execution as `skipped` and logs a warning (TODO Phase 1 for the real
    engine).
  - `RealTimeService` — general live-update emitter.
  - `SyslogService` — listens for incoming syslog messages.
  - `VulnerabilityBaselineService` — computes per-asset baseline deviations (z-score).
- **Database** — PostgreSQL via Knex. Connection comes from `DATABASE_URL` or the discrete
  `DB_HOST/PORT/USER/PASSWORD/NAME` vars (`src/config/dbConfig.js`). The schema is created
  by migrations in `src/migrations/`; a dev seed lives in `src/seeds/`. On boot the
  connection is checked but not fatally required — if Postgres is down the server still
  starts, `/health` reports `degraded`, and authenticated routes fail at query time.
- **Redis** — used for caching / live features (`src/config/redis.js`).

## Data flow (typical request)

1. A module component calls a method on `api.ts` (e.g. `api.createUser(input)`).
2. `api.ts` issues `fetch` to `${VITE_API_URL}/users` with the JWT header and JSON body.
3. The Express route (`routes/users.js`, mounted at `/api/users` behind `requireAuth`)
   validates, writes to Postgres via Knex, and returns `{ success, data }`.
4. `api.ts` normalizes the response row into the typed `User` and returns it.
5. The component refetches its list (or updates state) and re-renders.
6. Server-initiated changes (e.g. a new correlated alert) are pushed over Socket.IO and
   handled by listeners in the shell/modules.

## Real-time (Socket.IO)

The backend emits events such as `correlated_alert`, `playbook_started`,
`playbook_skipped`, and general live updates. The frontend subscribes to keep dashboards
and module views current without polling.

## Deployment

`docker-compose.production.yml` builds the frontend (`Dockerfile.frontend`, served by
nginx) and the backend, and bundles Postgres and Redis. `DATABASE_URL` is derived from the
`POSTGRES_*` variables. See [`FRESH_VM_DEPLOYMENT.md`](FRESH_VM_DEPLOYMENT.md) for the
supported local-Postgres path.
