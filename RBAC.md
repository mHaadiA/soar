# Role-Based Access Control (RBAC)

CyberSOC enforces role-based authorization on **every** authenticated API route.
Authentication (`requireAuth`) establishes *who* you are (from the HttpOnly auth
cookie, or a transitional `Authorization: Bearer` token); authorization
(`middleware/rbac.js`) decides *what* you may do. Unauthorized roles receive
`403 Forbidden`; unauthenticated requests receive `401`.

## Role model

| Role | Intent |
|---|---|
| `admin` | Full access, including user/role/integration/license management. |
| `analyst` | SOC analyst — triage and investigate; manage alerts, incidents, assets. |
| `hunter` | Threat hunter — create and run hunts/queries. |
| `responder` | Incident responder (IR) — drive incidents, forensics, containment. |
| `compliance` | GRC/compliance officer — manage frameworks, controls, assessments. |
| `auditor` | **Read-only** across the entire platform. |

**Role groups** used by the policy:

- `OPERATORS` = `admin`, `analyst`, `hunter`, `responder`, `compliance`
  — every non-auditor role; may perform routine create/update operations.
- `ADMIN_ONLY` = `admin` — destructive and administrative actions.
- *Any authenticated role* — reads (open by default).

The seeded roles (`backend/src/seeds/01_dev_seed.js`) are `analyst` and
`responder`; `admin` is created by the bootstrap migration. `hunter`,
`compliance`, and `auditor` are part of the model and can be assigned to users.

## How it is enforced

Each route group is mounted in `backend/src/server.js` as:

```js
app.use('/api/<resource>', requireAuth, rbac(policy({ ... })), <router>);
```

`policy()` is **method-aware**: `GET`/`HEAD` are open to any authenticated role by
default; `POST`/`PUT`/`PATCH` require the `write` roles; `DELETE` requires the
`remove` roles (admin by default). `rbac()` delegates the actual check to the
unit-tested `authorize([...])` middleware. Reads can be restricted per resource by
passing `read`.

## Permission matrix

Legend: **A**=admin, **An**=analyst, **H**=hunter, **R**=responder,
**C**=compliance, **Au**=auditor. ✓ = allowed.

| Resource (mount) | Read (GET) | Create/Update (POST/PUT/PATCH) | Delete / Admin |
|---|---|---|---|
| Alerts `/api/alerts` | all roles | — | — |
| Threats `/api/threats` | all roles | — | — |
| Dashboard `/api/dashboard` | all roles | — | — |
| Executive `/api/executive` | all roles | — | — |
| Honeypots `/api/honeypots` | all roles | — | — |
| Forensics `/api/forensics` | all roles | — | — |
| Intelligence `/api/intelligence` | all roles | — | — |
| Playbooks `/api/playbooks` | all roles | — | — |
| Cloud `/api/cloud` | all roles | — | — |
| Assets `/api/assets` | all roles | OPERATORS (create, scan, automation, vuln) | — |
| Incidents `/api/incidents` | all roles | OPERATORS (create, update, status, notes) | — |
| Zero Trust `/api/zero-trust` | all roles | OPERATORS (policies) | — |
| Threat Hunting `/api/threat-hunting` | all roles | OPERATORS (hunts) | — |
| Reports `/api/reports` | all roles | OPERATORS (templates) | — |
| Compliance/GRC `/api/compliance`, `/api/grc` | all roles | OPERATORS (frameworks, controls, assess, verify) | — |
| Integrations `/api/integrations` | all roles | OPERATORS — connector **actions** (test, sync, webhook, test-syslog) | **admin** — create, update, status, delete |
| Licensing `/api/licensing` | all roles | — | **admin** — create license |
| Users `/api/users` | **admin** | **admin** — create user | **admin** |
| Roles `/api/roles` | **admin** | — | — |

Notes:

- **Auditor** is read-only everywhere — it is intentionally excluded from
  `OPERATORS`, so every mutating route returns 403 for it.
- **User and role data** is admin-only even for reads (account enumeration is
  sensitive). The UI's User Management screen already degrades gracefully for
  non-admins.
- **Integrations** is the one mount with mixed semantics: managing connectors
  (create/update/enable-disable/delete) is admin, while *running* a connector
  action is an operator task; reads stay open.
- The `POST /api/integrations/:id/webhook` ingestion endpoint is an operator
  write. External callers should authenticate with a Bearer service token (which
  is also CSRF-exempt).

## Tests

`backend/src/middleware/auth.test.js` unit-tests `authorize()`;
`backend/src/routes/rbac.test.js` exercises the live mounts end-to-end — asserting
401 without a token, 403 for unauthorized roles, and pass-through for authorized
roles across reads, operator writes, admin-only management, and the integrations
action/management split.
