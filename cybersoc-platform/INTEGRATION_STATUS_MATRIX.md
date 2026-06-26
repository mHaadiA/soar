# Integration Status Matrix

Generated: 2026-06-19 01:38 UTC

Final source: `GET /api/integrations/status`.

| Integration | Container | Endpoint Used By Backend | Status | Health | Notes |
|---|---|---|---|---|---|
| CyberSOC Backend/API | `cybersoc-platform-backend-1` | `http://backend:3001/health` | reachable | healthy | JSON health route verified |
| Frontend / Proxy | `cybersoc-platform-frontend-1` | `http://frontend/healthz` | reachable | healthy | Main UI/proxy route verified |
| Wazuh Manager | `cybersoc-wazuh-manager-1` | `https://cybersoc-wazuh-manager-1:55000` | reachable | healthy | Auth and API data verified |
| Wazuh Dashboard | `cybersoc-wazuh-dashboard-1` | `https://127.0.0.1:5601` | reachable | healthy | TCP listener verified; browser URL remains HTTPS |
| Wazuh Indexer | `cybersoc-platform-wazuh-indexer-1` | `https://cybersoc-platform-wazuh-indexer-1:9200` | reachable | green | Cluster health green |
| Elasticsearch | `cybersoc-platform-elasticsearch-1` | `http://elasticsearch:9200/_cluster/health` | reachable | healthy | Live cluster endpoint verified |
| PostgreSQL | `cybersoc-platform-postgres-1` | `postgres:5432` | reachable | healthy | Backend DB connection verified |
| Redis | `cybersoc-platform-redis-1` | `redis:6379` | reachable | healthy | Backend Redis client connected |
| RabbitMQ | `cybersoc-rabbitmq` | `http://172.19.0.1:15672/api/overview` | reachable | healthy | Running on another Docker network; probed via host-published management port |
| Prometheus | `cybersoc-prometheus` | `http://172.19.0.1:9090/-/ready` | reachable | healthy | Running on another Docker network; probed via host-published port |
| Grafana | `cybersoc-platform-grafana-1` | `http://grafana:3000/api/health` | reachable | healthy | API health verified |
| TheHive | `cybersoc-thehive-1` | `http://thehive:9000/api/status` | reachable | healthy | Backend now reaches TheHive through the shared integration network; missing Elasticsearch index was created and TheHive restarted cleanly |
| MISP | `cybersoc-misp-1` | `https://misp/users/login` | reachable | healthy | MySQL 8 CPU incompatibility was worked around with MySQL 5.7, schema imported, migrations completed through DB version 115, and web readiness probe fixed |
| Cortex | `cybersoc-cortex-1` | `http://cortex:9001/api/status` | reachable | healthy | Backend now reaches Cortex through the shared integration network |
| Cassandra | `cybersoc-cassandra-1` | `cassandra:9042` | reachable | healthy | Backend TCP probe succeeds through the shared integration network |
| Syslog Ingestion | `cybersoc-platform-backend-1` | `127.0.0.1:5514` | reachable | healthy | Listener verified |

Summary: 16 total, 16 connected, 0 degraded, 0 unavailable.
