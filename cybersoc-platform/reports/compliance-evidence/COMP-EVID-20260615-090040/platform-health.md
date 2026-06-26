# Platform Health Evidence

Generated: Mon Jun 15 09:00:41 AM UTC 2026

## API Health
/api/health HTTP 200 time 0.024025s size 89
{"status":"healthy","service":"cybersoc-api-shim","timestamp":"2026-06-15T09:00:41.523Z"}
/api/threats HTTP 200 time 0.025830s size 49
{"success":true,"data":[],"threats":[],"count":0}
/api/executive/metrics HTTP 200 time 0.029328s size 2711
{"success":true,"data":[{"id":"metric-threat-events","metricName":"Threat Events","metricType":"security","value":0,"targetValue":0,"unit":"events","trend":"up","periodStart":"2026-06-14T09:00:41.616Z","periodEnd":"2026-06-15T09:00:41.616Z"},{"id":"metric-events-24h","metricName":"Events Last 24h","metricType":"operational","value":0,"targetValue":0,"unit":"events","trend":"up","periodStart":"2026-06-14T09:00:41.616Z","periodEnd":"2026-06-15T09:00:41.616Z"},{"id":"metric-open-alerts","metricName

## Container Status
NAMES                               STATUS                    PORTS
cybersoc-postgres                   Up 4 days (healthy)       
cybersoc-redis                      Up 4 days (healthy)       
cybersoc-rabbitmq                   Up 4 days (healthy)       4369/tcp, 5671/tcp, 0.0.0.0:5672->5672/tcp, [::]:5672->5672/tcp, 15671/tcp, 15691-15692/tcp, 25672/tcp, 0.0.0.0:15672->15672/tcp, [::]:15672->15672/tcp
cybersoc-prometheus                 Up 4 days                 0.0.0.0:9090->9090/tcp, [::]:9090->9090/tcp
cybersoc-siem-soar-wazuh-ui         Up 4 days                 443/tcp, 0.0.0.0:8088->80/tcp
cybersoc-command-center-api         Up 25 hours               3001/tcp
cybersoc-platform-frontend-1        Up 4 days (healthy)       0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp
cybersoc-platform-backend-1         Up 25 hours (healthy)     127.0.0.1:3001->3001/tcp, 0.0.0.0:5514->5514/tcp, 0.0.0.0:5514->5514/udp, [::]:5514->5514/tcp, [::]:5514->5514/udp
cybersoc-platform-api-shim-1        Up 25 hours               3001/tcp, 3101/tcp
cybersoc-platform-postgres-1        Up 4 days (healthy)       127.0.0.1:5432->5432/tcp
cybersoc-wazuh-dashboard-1          Up 25 hours               443/tcp, 0.0.0.0:5601->5601/tcp
cybersoc-wazuh-manager-1            Up 4 days                 1514-1516/tcp, 514/udp, 55000/tcp
cybersoc-wazuh-live-api             Up 25 hours (unhealthy)   3001/tcp
cybersoc-platform-redis-1           Up 4 days                 127.0.0.1:6379->6379/tcp
cybersoc-platform-grafana-1         Up 4 days                 127.0.0.1:3000->3000/tcp
cybersoc-platform-elasticsearch-1   Up 4 days                 9300/tcp, 127.0.0.1:9201->9200/tcp
cybersoc-platform-wazuh-indexer-1   Up 4 days (healthy)       127.0.0.1:9200->9200/tcp
cybersoc-thehive-1                  Up 14 seconds             127.0.0.1:9000->9000/tcp
cybersoc-misp-1                     Up 4 days                 127.0.0.1:8443->443/tcp
cybersoc-cortex-1                   Up 4 days                 127.0.0.1:9001->9001/tcp
cybersoc-cassandra-1                Up 4 days                 7000-7001/tcp, 7199/tcp, 9042/tcp, 9160/tcp
