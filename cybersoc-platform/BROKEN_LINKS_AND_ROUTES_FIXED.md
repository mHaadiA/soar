# Broken Links And Routes Fixed

Generated: 2026-06-19 01:38 UTC

## Fixed

- Main frontend HTTP `/health` now returns backend JSON instead of redirecting to HTTPS.
- Main frontend HTTP `/api/*` now proxies to the backend JSON API instead of redirecting to HTTPS.
- HTTPS `/api/health` now reaches the backend health API instead of the API shim.
- Added stable backend JSON routes for SOC source health, integration registry, digital twin, geolocation, performance, assets, Wazuh, TheHive, MISP, Cortex, Prometheus, ingestion, and syslog modules.
- Recreated/restarted backend and 8088 command-center services so Docker DNS points at live containers.
- `http://127.0.0.1:8088/cybersoc-api/overview` now returns JSON instead of an HTML 502.
- Wazuh Dashboard UI links use `WAZUH_UI_URL`, defaulting to `https://127.0.0.1:5601`.
- Removed stale frontend/proxy dependency on `127.0.0.1:8099`; remaining `:8099` references are internal Docker upstreams for command-center API containers.
- Repaired integration network paths so backend API routes for TheHive, MISP, Cortex, and Cassandra no longer report DNS/timeouts.
- Repaired MISP readiness route from an auth-redirect/error-prone root probe to `https://misp/users/login` with the correct HTML accept header.

## Active Code Paths Confirmed

- Root frontend/proxy: `Dockerfile.frontend`, `nginx.conf`, `src/`
- Root backend: `backend/src/server.js`
- Contract API routes: `backend/src/routes/platformContract.js`
- API shim: `api-shim/shim.js`
- 8088 UI: `siem-soar-wazuh-ui/nginx-standalone.conf`
- Command-center API: `cybersoc-command-center-api/server.js`
- Wazuh live API: `wazuh-live-api`

## Validation

```bash
curl -skS -i http://127.0.0.1/health
curl -skS -i http://127.0.0.1/api/integrations/status
curl -skS -i http://127.0.0.1:8088/cybersoc-api/overview
rg -n "127\\.0\\.0\\.1:8099|localhost:8099" -g '!node_modules/**' -g '!backups/**' -g '!dist/**' .
```
