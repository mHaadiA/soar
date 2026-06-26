# Alert Workflow Fix Report

Backup path: `./backups/soc_ui_realdata_fix_20260619_091534`

## Fixes
- Added real JSON routes:
  - `GET /api/alerts`
  - `GET /api/alerts/:id`
  - `POST /api/alerts/:id/start-investigation`
  - `POST /api/alerts/:id/create-incident`
- Frontend Alerts page now calls `/api/alerts`, not the old SOC workflow path.
- Removed visible `Backend workflow not enabled` fallbacks.
- Alerts are normalized from Wazuh Indexer and persisted PostgreSQL alerts with severity, status, source, product, rule, timestamp, asset, IPs, MITRE, description, and raw evidence.
- Start Investigation creates/updates `soc_investigations` and writes `soc_action_audit`.
- Create/Link Incident creates a local incident from the live alert snapshot if TheHive is not configured for case creation.

## Validation Result
- `GET /api/alerts?limit=5`: HTTP 200, fresh Wazuh alerts plus persisted historical alert evidence.
- `GET /api/alerts/wazuh-1781861470.177159`: HTTP 200 with raw Wazuh evidence.
- `POST /api/alerts/wazuh-1781861470.177159/start-investigation`: HTTP 200, created `investigation-2c5abda87332`.
- `POST /api/alerts/wazuh-1781861470.177159/create-incident`: HTTP 201, created `INC-20260619-2C5ABD`.
- `GET /api/alerts/wazuh-1781861470.177159`: HTTP 200, returns `incidentNumber: INC-20260619-2C5ABD`.

Security warning: analyst workflow actions are localhost/bootstrap-safe in this lab. Production should require authenticated RBAC and non-default Wazuh credentials.
