# Broken Buttons Fixed

- `Register / Refresh Integrations` is backed by `POST /api/soc/admin/register-integrations`.
- `Start Investigation` is backed by `POST /api/alerts/:id/start-investigation`.
- `Create / Link Incident` is backed by `POST /api/alerts/:id/create-incident`.
- Asset agent deployment workflow is backed by `POST /api/assets/:id/deploy-agent`.
- Digital Twin no longer treats HTTP 200 degraded payloads as frontend failures.
- Alerts workflow no longer displays `Backend workflow not enabled`.
- SOC Performance no longer exposes the missing `vw_day21_steady_state_soc_metrics` relation as UI content.

State-changing button clicks were not mass-executed during the browser sweep. The related APIs were tested separately to avoid creating uncontrolled live SOC records.
