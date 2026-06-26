# Platform Health Evidence

Generated: Mon Jun 22 09:00:31 AM UTC 2026

## API Health
/api/health HTTP 200 time 0.021428s size 647
{"success":true,"status":"ok","generated_at":"2026-06-22T09:00:31.889Z","generatedAt":"2026-06-22T09:00:31.889Z","freshness":{"state":"awaiting_data","status":"empty","latest_event_at":null,"lastEventAt":null,"age_seconds":null,"warnings":[]},"dataFreshness":{"lastEventSeen":null,"eventFreshnessMinutes":null},"data_sources":["postgres.connection","redis.connection"],"sourceViews":["postgres.connection","redis.connection"],"warnings":[],"data":{"service":"cybersoc-backend","database":true,"redis"
/api/threats HTTP 200 time 0.029464s size 198513
{"success":true,"data":[{"id":"wazuh-threat-c8c1918c964c2bcf5bfaa867edf87614e289ed2b","timestamp":"2026-06-20T18:39:11.794Z","severity":"medium","type":"Sangfor security/platform event detected","source":"e0ae41439945","destination":"e0ae41439945","description":"SCP|p2|2026-06-19 19:09:16 +0000 UTC|host|SangforCompute1|admin|High Host Swap Partition Usage|The memory swap partition usage of the host (10.50.245.160) is 20.20%, which is greater than the threshold of 10%","status":"active","indicato
/api/executive/metrics HTTP 200 time 0.019808s size 2717
{"success":true,"data":[{"id":"metric-threat-events","metricName":"Threat Events","metricType":"security","value":503,"targetValue":0,"unit":"events","trend":"up","periodStart":"2026-06-21T09:00:31.976Z","periodEnd":"2026-06-22T09:00:31.976Z"},{"id":"metric-events-24h","metricName":"Events Last 24h","metricType":"operational","value":0,"targetValue":0,"unit":"events","trend":"up","periodStart":"2026-06-21T09:00:31.976Z","periodEnd":"2026-06-22T09:00:31.976Z"},{"id":"metric-open-alerts","metricNa

## Container Status
NAMES                               STATUS                  PORTS
cybersoc-platform-frontend-1        Up 38 hours (healthy)   0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp
cybersoc-platform-backend-1         Up 38 hours (healthy)   127.0.0.1:3001->3001/tcp, 0.0.0.0:5514->5514/tcp, 0.0.0.0:5514->5514/udp, [::]:5514->5514/tcp, [::]:5514->5514/udp
cybersoc-platform-elasticsearch-1   Up 47 hours             9300/tcp, 127.0.0.1:9201->9200/tcp
cybersoc-platform-redis-1           Up 3 days               127.0.0.1:6379->6379/tcp
cybersoc-misp-db-compatible         Up 3 days               3306/tcp, 33060/tcp
cybersoc-platform-api-shim-1        Up 3 days               3001/tcp, 3101/tcp
cybersoc-wazuh-live-api             Up 3 days               3001/tcp
cybersoc-command-center-api         Up 3 days               3001/tcp
cybersoc-postgres                   Up 11 days (healthy)    
cybersoc-redis                      Up 11 days (healthy)    
cybersoc-rabbitmq                   Up 11 days (healthy)    4369/tcp, 5671/tcp, 0.0.0.0:5672->5672/tcp, [::]:5672->5672/tcp, 15671/tcp, 15691-15692/tcp, 25672/tcp, 0.0.0.0:15672->15672/tcp, [::]:15672->15672/tcp
cybersoc-prometheus                 Up 11 days              0.0.0.0:9090->9090/tcp, [::]:9090->9090/tcp
cybersoc-siem-soar-wazuh-ui         Up 3 days               443/tcp, 0.0.0.0:8088->80/tcp
cybersoc-platform-postgres-1        Up 11 days (healthy)    127.0.0.1:5432->5432/tcp
cybersoc-wazuh-dashboard-1          Up 8 days               443/tcp, 0.0.0.0:5601->5601/tcp
cybersoc-wazuh-manager-1            Up 11 days              1514-1516/tcp, 514/udp, 55000/tcp
cybersoc-platform-grafana-1         Up 11 days              127.0.0.1:3000->3000/tcp
cybersoc-platform-wazuh-indexer-1   Up 11 days (healthy)    127.0.0.1:9200->9200/tcp
cybersoc-thehive-1                  Up 3 days               127.0.0.1:9000->9000/tcp
cybersoc-misp-1                     Up 3 days               127.0.0.1:8443->443/tcp
cybersoc-cortex-1                   Up 11 days              127.0.0.1:9001->9001/tcp
cybersoc-cassandra-1                Up 11 days              7000-7001/tcp, 7199/tcp, 9042/tcp, 9160/tcp
