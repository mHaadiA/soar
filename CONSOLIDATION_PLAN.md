# CyberSOC Repository Consolidation Plan

**Status: PROPOSAL — awaiting owner approval. Nothing has been moved or deleted.**

This plan compares the parallel app trees in the repository, recommends a canonical
source of truth, and proposes a *safe, reversible* mechanism for retiring the rest. Per
the Phase 0 brief, **no archival/removal will be executed until the canonical choice and
the archive list below are approved.**

> The repository root is the user's **home directory** (`/home/sajjad`). Personal dotfiles
> and secret dirs are correctly gitignored, but it explains much of the noise. **2,324
> files are tracked**, of which ~57% are machine-generated artifacts or built bundles.

---

## 0. The decision that must be made first (important)

There are **two app trees that both look canonical**, and they disagree about what is
"live":

| | Root app (`src/`, `backend/`) | `cybersoc-platform/` (superset) |
|---|---|---|
| What the brief/CLAUDE.md call "the app" | ✅ yes | — |
| What the **root** `docker-compose.production.yml` builds | ✅ yes | — |
| What is **actually running in production now** | — | ✅ `docker inspect` shows live containers `cybersoc-platform-*` were built from `cybersoc-platform/docker-compose.production.yml` |
| Frontend modules | 16 classic modules, hand-edited | classic + 50 "worldclass" modules, more recently edited |
| Backend routes / migrations | 25 routes / 7 migrations | 32 routes / 9 migrations (superset) |
| Independent git history | no (single squashed commit in the outer repo) | ✅ yes — `cybersoc-platform/.git` has real history + a remote |

**This is the core question for you:** do we make the **lean root app** canonical (and
retire the `cybersoc-platform` line), or adopt the **richer, currently-deployed
`cybersoc-platform` app** as canonical (and retire root)?

**My recommendation:** make the **root app canonical** and consolidate selectively from
`cybersoc-platform/`. Rationale: it is the tree the brief, `CLAUDE.md`, and the root
production compose all treat as the product; it is clean (no nested repo, far less
generated cruft); and Phase 0's Definition-of-Done is anchored on it (`npm run build`,
`cd backend && npm test`). **But** because `cybersoc-platform/` is what is deployed *right
now* and is more feature-complete, this is genuinely your call, not mine — hence the gate.
Whatever you choose, the two trees should collapse to **one**.

> All Phase 0 code fixes (playbook crash, ML naming, create flows, seeds) were applied to
> the **root** app as the brief directed. The identical playbook crash also exists in
> `cybersoc-platform/backend` (`IntegrationService.js` + `ThreatDetectionService.js`); if
> you pick `cybersoc-platform` as canonical, those fixes must be ported there.

---

## 1. Tree inventory

| Tree | Tracked files | What it is |
|---|---|---|
| `src/` + `backend/` (root) | ~94 | The lean root app (canonical candidate) |
| `cybersoc-platform/` | ~2,151 | Superset: a fuller fork **plus** ~926 generated artifacts, built UI bundles, 7+ parallel frontends, and its own nested `.git` |
| `soc-platform/` | 14 | A separate older docker SOC stack (Wazuh/Authelia/Traefik/Grafana). **Contains tracked secrets.** |
| `soc-command-center/` | 1 | A single placeholder file (`src/pages/Alerts.jsx`, "Implementation pending") |
| `cybersoc-debug/` | 6 | Ad-hoc `docker ps` dumps + container logs |
| `design/` | 19 | Static HTML mockups + screenshots + one `DESIGN.md` |
| `supabase/` | 3 | SQL migrations for an optional/unused Supabase path |
| `wazuh-dashboard/`, `wazuh-indexer/` | 1 each | **KEEP** — mounted by `docker-compose.production.yml` |
| `guardian_e2e_review_handoff_v1/` | 2 | One-off review handoff bundle |

---

## 2. Frontend comparison

The root build chain points **only** at root `src/`: `index.html` → `/src/main.tsx`,
`package.json build` → `dist/`, `Dockerfile.frontend` copies the prebuilt `dist/`, and the
root `docker-compose.production.yml` serves it. Nothing in the root stack references
`cybersoc-platform/`.

`cybersoc-platform/src/` is a richer, more recently edited "worldclass" fork (87 vs 23
`.tsx` files; 52 vs 19 lazy module imports) with its **own** complete build chain and a
second production compose. It is not dead code — it is a parallel product line.

Under `cybersoc-platform/` there are also ~9 sibling frontend trees, classifiable as:

| Dir | Classification |
|---|---|
| `frontend-worldclass-ui/` | published static build — **possibly live** (its `data/*.json` are actively written; they are the modified files in `git status`). Verify before removing. |
| `siem-soar-wazuh-ui/` | published static app served on `:8088` by two compose files — **possibly live**. Verify before removing. |
| `frontend-final-ui/`, `frontend-worldclass-prototype/`, `frontend-prototypes/` (dated snapshots), `frontend-ui-extensions/`, `ui-published/` | prototypes / published snapshots / data fragments — dead weight |
| `siemsoar-react-app/`, `worldclass-siem-frontend/`, `soc-command-center/` (nested) | three abandoned standalone React experiments (each with its own `node_modules`, differing React/Vite versions) |

**Recommendation:** keep root `src/` as the canonical frontend; consciously merge-or-retire
`cybersoc-platform/src/`; archive the prototype/snapshot/experiment trees after confirming
no running container mounts the two "possibly live" ones.

---

## 3. Backend comparison

`diff -rq` of the two `backend/src` trees shows **27 differing entries** — they have
**diverged**, neither is a clean superset:

- **Routes:** `cybersoc-platform` is a file-superset (+7 routes: `account`, `assets-upgraded`,
  `platformContract`, `soc`, `topology`, …). 6 shared routes differ.
- **Migrations:** `cybersoc-platform` is a superset (+2: `seed_integrations`,
  `add_containment_audit`).
- **Services:** genuinely split — root has `GrcService`/`WazuhGrcService` (+ a `/api/grc`
  mount); `cybersoc-platform` dropped those and refactored GRC into `WazuhService` +
  rewritten `compliance.js`/`soc.js` (+ `GeoService`, `IntegrationHealthService`).
- `middleware/auth.js`, `server.js`, `utils/logger.js` differ; `package.json`/`Dockerfile`
  are byte-identical.

**The deployed backend is `cybersoc-platform/backend/`** (confirmed via `docker inspect`).
The root `backend/` is an older fork (~June 7).

**Recommendation (paired with the §0 decision):** if root is canonical, treat
`cybersoc-platform/backend` as the reference to **salvage from, then retire** — and before
retiring root, confirm whether the GRC delta (`GrcService`/`WazuhGrcService`, `/api/grc`)
is still needed or has been superseded. Either way, end Phase 0 with **one** backend and
**one** production compose.

---

## 4. Dead-tree disposition

| Tree | Referenced by active app? | Secrets? | Proposed disposition |
|---|---|---|---|
| `soc-platform/` | No | **YES** (see §6) | **Archive — but rotate/scrub secrets first** |
| `soc-command-center/` | No | No | Archive |
| `cybersoc-debug/` | No | No (logs only) | Archive |
| `design/` | No | No | Archive (keep as design history) |
| `guardian_e2e_review_handoff_v1/` | No | Low (demo creds in README) | Archive |
| `supabase/` | Indirect/optional | No | **Owner decision** — keep if the optional Supabase path is in use, else archive |
| `wazuh-dashboard/`, `wazuh-indexer/` | **Yes** (compose mounts) | No | **KEEP** |
| `*.tar.gz` installers, `guardian_*.tar.gz/.sha256` | No | No | Already gitignored — safe to delete from disk |

---

## 5. Repository hygiene (generated artifacts & nested git)

These are tracked but should not be in version control. Removing them drops ~1,317 of
2,324 tracked files (~57%) and stops a ~48-file/day growth:

| Category | Tracked files | Action |
|---|---|---|
| `cybersoc-platform/reports/**` (performance, compliance-evidence, daily, …) | ~846 | `.gitignore` + `git rm --cached`; archive offline. **Still actively generated** (5 new files today). |
| `cybersoc-platform/exports/containment/**` | 80 | `.gitignore` + `git rm --cached` |
| Built UI bundles (`frontend-prototypes/`, `frontend-worldclass-ui/`, `frontend-worldclass-prototype/` hashed assets) | ~274 | `.gitignore` + `git rm --cached` (rebuild from source) |
| `cybersoc-platform/audit-artifacts/**` (Playwright PNG/JSON) | 52 | `.gitignore` + `git rm --cached` |
| `cybersoc-platform/ui-published/scorecards.json` | 1 | `.gitignore` + `git rm --cached` |

**Nested `.git`:** `cybersoc-platform/.git` is a full independent repo (own remote) — **not**
a submodule and **not** tracked by the parent. It is ~14 GB on disk (≈13 GB is un-GC'd
garbage). Two-divergent-sources-of-truth risk. Clean fix (do **not** execute yet): after
confirming all its commits are pushed, either convert it to a proper submodule or flatten
it (back up and remove the inner `.git`); run `git gc --prune=now` inside it first to
reclaim space.

---

## 6. Secrets to handle BEFORE any archival (do not just move these)

Tracked, secret-bearing files (paths only):

- `soc-platform/config/authelia/users_database.yml` — Authelia user DB (likely Argon2
  hashes). Committed.
- `soc-platform/generate_soc.py` — embeds ~14 plaintext credential assignments it writes to
  `.env`. Committed. Also hardcodes `/home/sajjad`.
- `cybersoc-platform/wazuh-docker/.../config/permanent_data.env` — a tracked `.env` that
  slipped past the ignore rules.

**These must be rotated and scrubbed from history (`git rm --cached` + add ignore rules,
and ideally history purge), not merely moved into an archive folder** — moving preserves
them in git history. (Constraint: I will not touch secrets without your go-ahead; this is
flagged, not actioned.)

---

## 7. Proposed safe mechanism (reversible, no hard delete)

1. **Tag a restore point first:** `git tag pre-consolidation-archive` (and/or branch
   `archive/pre-consolidation`) so the exact current state is always recoverable.
2. **Move dead trees into `archive/`** within the repo (e.g. `git mv soc-command-center
   archive/soc-command-center`) so they remain in history and on disk but out of the way —
   *except* secret-bearing trees, which get the rotate-then-`git rm --cached` treatment in §6.
3. **Stop tracking generated artifacts** (§5): add `.gitignore` entries, then
   `git rm -r --cached` the paths (files stay on disk; just untracked). Optionally archive
   them to object storage if retention is required.
4. **Nested `.git` (§5):** handled separately after confirming its remote is current.
5. Each step is its own atomic commit, fully revertible via the tag in step 1.

---

## 8. Exactly what I'd archive vs keep (pending approval)

**Archive (move to `archive/`):** `soc-command-center/`, `cybersoc-debug/`, `design/`,
`guardian_e2e_review_handoff_v1/`, and (after §6 secret-scrub) `soc-platform/`.

**Untrack as generated (gitignore + `rm --cached`):** `cybersoc-platform/reports/`,
`cybersoc-platform/exports/`, `cybersoc-platform/audit-artifacts/`,
`cybersoc-platform/ui-published/`, and the built UI bundle dirs.

**Keep:** root `src/` + `backend/` (canonical, pending §0), `wazuh-dashboard/`,
`wazuh-indexer/`, `docker-compose.production.yml`, the active docs, and `supabase/`
*if* the optional path is in use.

**Verify-before-touch (possibly live):** `cybersoc-platform/frontend-worldclass-ui/`
(actively written data) and `cybersoc-platform/siem-soar-wazuh-ui/` (served on `:8088`).

**Decide separately (§0):** the fate of the entire `cybersoc-platform/` app line and its
nested repo — the biggest item, and the one I most need your direction on.

---

## 9. What I need from you to proceed

1. **Canonical choice:** root app (my recommendation) **or** `cybersoc-platform`?
2. **Approve the archive list** in §8 (and whether `supabase/` stays).
3. **Green-light the secret rotation/scrub** in §6 (or tell me you'll handle it).
4. Confirm the `archive/`-folder mechanism (§7) vs. a separate `archive` branch/tag only.

On approval I will execute the agreed moves as small, reversible commits behind the
`pre-consolidation-archive` tag.
