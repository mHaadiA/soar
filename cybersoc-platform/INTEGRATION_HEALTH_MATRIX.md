# Integration Health Matrix

Validated through `/api/integrations/status` and individual status endpoints.

Result: API returned JSON 200 and no integration-status warnings in the final matrix.

Verified endpoints:

- CyberSOC backend/API
- Frontend/proxy
- Wazuh Manager API
- Wazuh Dashboard reachability
- Wazuh Indexer
- Elasticsearch
- PostgreSQL
- Redis
- RabbitMQ management endpoint
- Prometheus
- Grafana
- TheHive
- MISP
- Cortex
- Cassandra TCP reachability
- Syslog listener

Important caveats:

- Duplicate/orphan API/UI containers still exist and should be rationalized.
- GeoIP is not configured, so geolocation remains degraded even though integration health is otherwise reachable.
- Integration health means reachable/configured, not that every tool has complete production-grade telemetry.
- Wazuh Manager background polling now honors the Docker lab self-signed certificate setting through `WAZUH_API_VERIFY_SSL=false`; final backend log window did not repeat the prior `DEPTH_ZERO_SELF_SIGNED_CERT` poller error.
