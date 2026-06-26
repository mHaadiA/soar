# archive/

Retired trees moved here during Phase 0 consolidation (owner-approved). They are kept in
version control for history but are **not part of the active application** and are not
built, served, or referenced by `src/`, `backend/`, or `docker-compose.production.yml`.

| Folder | What it was |
|---|---|
| `soc-command-center/` | A single placeholder React file (`src/pages/Alerts.jsx`, "Implementation pending"). |
| `cybersoc-debug/` | Ad-hoc debug dumps (`docker ps` output; container logs are ignored). |
| `design/` | Static HTML mockups + screenshots and a `DESIGN.md` (design history). |
| `guardian_e2e_review_handoff_v1/` | A one-off E2E review / coder-handoff bundle. |

## Restore

The pre-consolidation state is tagged. To inspect or restore:

```bash
git show pre-consolidation-archive            # the exact prior state
git checkout pre-consolidation-archive -- <path>   # restore a specific path
```

## Not moved here

- `soc-platform/` was **untracked** (not archived in-repo) because it carried committed
  secrets — it remains on disk but out of git; rotate its credentials before reuse.
- Generated artifacts and built UI bundles under `cybersoc-platform/` were untracked
  (gitignored), not moved — they remain on disk and can be regenerated.
- The fate of the larger `cybersoc-platform/` application tree itself is a separate
  decision (see `../CONSOLIDATION_PLAN.md`); it was **not** archived in this pass.
