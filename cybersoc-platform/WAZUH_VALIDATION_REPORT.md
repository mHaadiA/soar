# Wazuh Validation Report

Wazuh Manager API validation from inside `cybersoc-platform-backend-1` succeeded and returned a JWT prefix.

Validated API routes:

- `GET /api/wazuh/summary`
- `GET /api/wazuh/agents`
- `GET /api/wazuh/alerts`
- `GET /api/wazuh/sca`
- `GET /api/wazuh/vulnerabilities`
- `GET /api/wazuh/fim`
- `GET /api/wazuh/mitre`
- `GET /api/wazuh/active-response`

Observed live values:

- Wazuh agents endpoint returns JSON 200.
- Wazuh Indexer alert searches return JSON 200.
- SOC Performance uses Wazuh alerts, Wazuh agents, SCA, and vulnerability index checks.
- `POST /api/soc/admin/sync-wazuh-threat-events` imports only real Wazuh Indexer alert documents into `postgres.threat_events`.
- Latest sync result after redeploy: `inserted=3`, `updated=497`, `skipped=0`, `total_seen=500`.
- Database validation after sync: `threat_events=500`, `parsed=500`, `normalized=500`, latest event `2026-06-20T18:39:11.794Z`.
- Parser Quality now reports score `90`; Data Quality now reports score `100`, both backed by the Wazuh-derived `threat_events` rows.
- Background integration polling now honors `WAZUH_API_VERIFY_SSL=false` for the Docker lab self-signed Wazuh Manager certificate. The final backend log window did not repeat the prior `DEPTH_ZERO_SELF_SIGNED_CERT` error.

Operational requirement:

Run or schedule `scripts/sync_wazuh_threat_events.sh` to keep normalized event freshness current. The script does not generate fake events.

Security warning:

`wazuh-wui:wazuh-wui` and `wazuh:wazuh` are development credentials only. Rotate Wazuh API, dashboard, and indexer credentials before production.
