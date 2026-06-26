# World-Class SOC Audit Fix Report

Generated: 2026-06-19 01:38 UTC

## Backup

- Backup path: `backups/worldclass_soc_audit_fix_20260618_203437`
- Backup was created before edits and includes compose files, env/config files, frontend/backend source, API shim/live API source, nginx config, package files, migration files, custom scripts, and command-center data.

## Services Inspected

- Main frontend/proxy: `cybersoc-platform-frontend-1`
- Main backend: `cybersoc-platform-backend-1`
- API shim: `cybersoc-platform-api-shim-1`
- Command Center API: `cybersoc-command-center-api`
- Additional 8088 UI: `cybersoc-siem-soar-wazuh-ui`
- Wazuh live API: `cybersoc-wazuh-live-api`
- Wazuh Manager, Dashboard, Indexer
- Elasticsearch, PostgreSQL, Redis, RabbitMQ, Prometheus, Grafana
- TheHive, MISP, Cortex, Cassandra
- Syslog listener on 5514/tcp and 5514/udp

## Files Changed

- `backend/src/routes/platformContract.js`
- `backend/src/server.js`
- `backend/src/services/WazuhService.js`
- `backend/src/services/GeoService.js`
- `docker-compose.production.yml`
- `docker-compose.cybersoc-command-center.yml`
- `docker-compose.wazuh-live-api.yml`
- `cybersoc-command-center-api/server.js`
- `Dockerfile.frontend`
- `nginx.conf`
- `nginx/nginx.conf`
- `eslint.config.js`

## Main Fixes

- Added a stable real-data API contract layer under `/api` with JSON envelopes, `status`, `generated_at`, `data_sources`, and `warnings`.
- Wired backend Wazuh API access to env vars with server-side token retrieval and caching.
- Wired Wazuh Indexer queries for alerts, vulnerabilities, MITRE, SCA, FIM, and active response.
- Repaired `/health` and `/api/health` proxy behavior so HTTP and HTTPS frontend/proxy paths return JSON.
- Removed misleading GeoIP fallback coordinates; private IPs are labelled `internal`, and missing MMDB returns `not_configured`.
- Added real integration registry/source health from live probes and persisted records where available.
- Added Wazuh-aware assets output and safe agent deployment command generation.
- Fixed Docker frontend build by generating lab self-signed certs in the image instead of requiring missing checked-in cert files.
- Repaired 8088 command-center API routing by restarting the UI after API recreation; it now returns JSON from `/cybersoc-api/overview`.
- Attached the backend, Redis, and Elasticsearch to the shared integration network used by TheHive/MISP/Cortex/Cassandra.
- Repaired TheHive startup by making Elasticsearch resolvable from the integration network and creating the missing `thehive_global` index.
- Repaired MISP runtime by replacing the incompatible MySQL 8 runtime with MySQL 5.7, importing `/var/www/MISP/INSTALL/MYSQL.sql`, running MISP migrations through database version 115, adding the missing Redis network alias, and using `/users/login` as the unauthenticated readiness probe.
- Corrected the production compose MISP DB image from `mysql:8.0` to `mysql:5.7` for this host.
- Fixed active frontend lint by excluding inactive/prototype trees from the active ESLint target.

## Endpoints Added Or Repaired

- `GET /health`
- `GET /api/health`
- `GET /api/me`
- `GET /api/integrations/status`
- `GET /api/soc/integrations/registry`
- `POST /api/soc/admin/register-integrations`
- `GET /api/soc/source-health`
- `GET /api/soc/digital-twin`
- `GET /api/soc/geolocation/status`
- `GET /api/soc/performance`
- `GET /api/assets`
- `GET /api/assets/:id`
- `GET /api/assets/:id/agent-status`
- `POST /api/assets/:id/deploy-agent`
- `GET /api/wazuh/summary`
- `GET /api/wazuh/agents`
- `GET /api/wazuh/alerts`
- `GET /api/wazuh/vulnerabilities`
- `GET /api/wazuh/sca`
- `GET /api/wazuh/fim`
- `GET /api/wazuh/mitre`
- `GET /api/wazuh/active-response`
- `GET /api/thehive/status`
- `GET /api/misp/status`
- `GET /api/cortex/status`
- `GET /api/prometheus/status`
- `GET /api/ingestion/status`
- `GET /api/syslog/status`

## Validation Results

- `docker compose -f docker-compose.production.yml config`: passed.
- `npm run build`: passed.
- `cd backend && npm test`: passed, 10 suites and 37 tests.
- `npm run lint`: passed.
- Wazuh auth inside backend: passed, token returned.
- `GET /health`: HTTP 200 JSON.
- `GET /api/integrations/status`: HTTP 200 JSON, 16 connected, 0 degraded, 0 unavailable.
- `GET /api/wazuh/summary`: HTTP 200 JSON with manager status, manager info, agent summary, and green indexer status.
- `GET /api/wazuh/agents`: HTTP 200 JSON with live Wazuh manager agent `000`.
- `GET /api/assets`: HTTP 200 JSON from PostgreSQL assets plus Wazuh enrollment status.
- `POST /api/assets/wazuh-agent-000/deploy-agent`: HTTP 200 JSON, command generated only, no remote execution.
- `GET /api/soc/geolocation/status`: HTTP 200 JSON, `not_configured`.
- `GET /api/prometheus/status`: HTTP 200 JSON, healthy.
- `GET http://127.0.0.1:8088/cybersoc-api/overview`: HTTP 200 JSON with live Wazuh Indexer alert data.

## Current Live Source Status

- Wazuh Manager API: reachable and authenticated.
- Wazuh Indexer: reachable, cluster status `green`.
- Wazuh Dashboard: service listener reachable, browser URL `https://127.0.0.1:5601`.
- Elasticsearch: reachable.
- PostgreSQL: reachable.
- Redis: reachable.
- RabbitMQ: reachable through host-published management endpoint.
- Prometheus: reachable through host-published ready endpoint.
- Grafana: reachable.
- Syslog ingestion: listener reachable on 5514.
- TheHive: reachable and healthy.
- MISP: reachable and healthy at the web readiness endpoint.
- Cortex: reachable and healthy.
- Cassandra: reachable and healthy.

## Security Notes

- Wazuh API credentials are consumed server-side from environment variables and are not exposed to browser JavaScript.
- Development defaults such as `wazuh-wui:wazuh-wui`, Wazuh Indexer `admin`, RabbitMQ defaults, Grafana defaults, and lab-generated TLS certs must be changed before production.
- `WAZUH_API_VERIFY_SSL=false` is acceptable only for this Docker lab unless a trusted CA is configured.

## Verification Commands

```bash
docker compose -f docker-compose.production.yml config
npm run build
cd backend && npm test
curl -skS -i http://127.0.0.1/health
curl -skS -i http://127.0.0.1/api/integrations/status
curl -skS -i http://127.0.0.1/api/soc/digital-twin
curl -skS -i http://127.0.0.1/api/soc/source-health
curl -skS -i http://127.0.0.1/api/soc/geolocation/status
curl -skS -i http://127.0.0.1/api/soc/performance
curl -skS -i http://127.0.0.1/api/assets
curl -skS -i http://127.0.0.1/api/wazuh/summary
curl -skS -i http://127.0.0.1/api/wazuh/agents
docker exec cybersoc-platform-backend-1 sh -lc 'curl -sk -u "$WAZUH_API_USER:$WAZUH_API_PASSWORD" "$WAZUH_API_URL/security/user/authenticate?raw=true" | head -c 80'
```
