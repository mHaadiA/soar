# Wazuh Integration Validation

Generated: 2026-06-19 01:38 UTC

## Configuration

- `WAZUH_API_URL=https://cybersoc-wazuh-manager-1:55000`
- `WAZUH_API_USER` is read from backend environment.
- `WAZUH_API_PASSWORD` is read from backend environment.
- `WAZUH_API_VERIFY_SSL=false` for this Docker lab.
- `WAZUH_UI_URL=https://127.0.0.1:5601`
- `WAZUH_INDEXER_URL=https://cybersoc-platform-wazuh-indexer-1:9200`

## Validation Results

- Backend container authentication test: passed.
- `GET /api/wazuh/summary`: HTTP 200 JSON.
- `GET /api/wazuh/agents`: HTTP 200 JSON.
- Live Wazuh agent observed: agent `000`, host `e0ae41439945`, status `active`, OS `Ubuntu`, version `Wazuh v4.7.0`.
- Wazuh Manager status route: returns manager daemons and manager info.
- Wazuh Indexer: cluster status `green`.
- Wazuh alert feed: 8088 command-center endpoint returned live Wazuh Indexer alerts from `wazuh-alerts-*`.
- Dashboard listener: reachable; browser URL is `https://127.0.0.1:5601`.

## Implemented Backend Routes

- `/api/wazuh/summary`
- `/api/wazuh/agents`
- `/api/wazuh/alerts`
- `/api/wazuh/vulnerabilities`
- `/api/wazuh/sca`
- `/api/wazuh/fim`
- `/api/wazuh/mitre`
- `/api/wazuh/active-response`
- `/api/soc/wazuh/status`
- `/api/soc/wazuh/agents`
- `/api/soc/wazuh/alerts`
- `/api/soc/wazuh/vulnerabilities`
- `/api/soc/wazuh/sca`
- `/api/soc/wazuh/fim`

## Required Command

```bash
docker exec cybersoc-platform-backend-1 sh -lc 'curl -sk -u "$WAZUH_API_USER:$WAZUH_API_PASSWORD" "$WAZUH_API_URL/security/user/authenticate?raw=true" | head -c 80'
```

Observed result: JWT token prefix returned.

## Security Warning

The confirmed development credentials `wazuh-wui:wazuh-wui` must be rotated before production. Keep Wazuh API and Wazuh Indexer credentials in environment variables or Docker secrets only.
