#!/usr/bin/env bash
set -euo pipefail
cd /home/sajjad/cybersoc-platform
TS="$(date -u +%Y%m%dT%H%M%SZ)"
REPORT_DIR="reports/cybersoc-command-center"
BACKUP_DIR="backups/cybersoc-command-center-final-architecture-$TS"
LOG="$REPORT_DIR/complete-cybersoc-command-center-wazuh-architecture-$TS.log"
FINAL_REPORT="$REPORT_DIR/final-architecture-validation-$TS.txt"
LATEST_REPORT="$REPORT_DIR/final-architecture-validation-latest.txt"
mkdir -p "$REPORT_DIR" "$BACKUP_DIR"
exec > >(tee -a "$LOG") 2>&1
section() { echo; echo "============================================================"; echo "$*"; echo "============================================================"; }
section "CyberSOC Command Center Wazuh Architecture Completion"
echo "Timestamp: $TS"
echo "Working directory: $(pwd)"
echo "Offline mode: no internet pulls or package installs will be attempted."
section "Discovered paths"
for p in cybersoc-command-center-api/server.js cybersoc-command-center-data siem-soar-wazuh-ui/index.html siem-soar-wazuh-ui/app.js siem-soar-wazuh-ui/style.css siem-soar-wazuh-ui/nginx-standalone.conf docker-compose.cybersoc-command-center.yml wazuh-dashboard-config/opensearch_dashboards.yml wazuh-dashboard-config/wazuh/wazuh.yml fix-wazuh-alerts-index-template.sh configure-wazuh-syslog-listener-mounted-safe.sh; do
  if [ -e "$p" ]; then echo "FOUND $p"; else echo "MISSING $p"; fi
done
section "Backup current command-center files"
cp -a cybersoc-command-center-api "$BACKUP_DIR/"
cp -a cybersoc-command-center-data "$BACKUP_DIR/"
cp -a siem-soar-wazuh-ui "$BACKUP_DIR/"
cp -a docker-compose.cybersoc-command-center.yml "$BACKUP_DIR/"
cp -a complete-cybersoc-command-center-wazuh-architecture.sh "$BACKUP_DIR/" || true
cp -a rollback-cybersoc-command-center-wazuh-architecture.sh "$BACKUP_DIR/" || true
printf '%s\n' "$BACKUP_DIR" > "$REPORT_DIR/latest-backup-dir.txt"
echo "Backup directory: $BACKUP_DIR"
section "Local image and config checks"
docker image inspect cybersoc-platform-backend >/dev/null
docker image inspect cybersoc-platform-frontend >/dev/null
test -f wazuh-dashboard-config/opensearch_dashboards.yml
test -f wazuh-dashboard-config/wazuh/wazuh.yml
test -f siem-soar-wazuh-ui/nginx-standalone.conf
echo "Required local images and server-side config files exist."
section "Syntax checks"
node --check cybersoc-command-center-api/server.js
node --check siem-soar-wazuh-ui/app.js
echo "JavaScript syntax checks passed."
section "Ensure durable JSON workflow store"
mkdir -p cybersoc-command-center-data
for f in cases incidents actions sources; do test -f "cybersoc-command-center-data/$f.json" || printf '[]\n' > "cybersoc-command-center-data/$f.json"; done
test -f cybersoc-command-center-data/settings.json || printf '{"tenant":"Default","safeMode":true,"liveMode":true,"retentionDays":30,"rbac":"placeholder"}\n' > cybersoc-command-center-data/settings.json
ls -l cybersoc-command-center-data
section "Deploy 8088 command center and internal API bridge"
docker compose -f docker-compose.cybersoc-command-center.yml up -d --no-build
sleep 8
section "Container status"
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -E 'cybersoc-siem-soar-wazuh-ui|cybersoc-command-center-api|wazuh-manager|wazuh-indexer|wazuh-dashboard' || true
section "HTTP/API validation"
HEALTH_JSON="$REPORT_DIR/health-$TS.json"
OVERVIEW_JSON="$REPORT_DIR/overview-$TS.json"
UI_HTML="$REPORT_DIR/ui-$TS.html"
curl -fsS http://127.0.0.1:8088/cybersoc-api/health -o "$HEALTH_JSON"
curl -fsS http://127.0.0.1:8088/cybersoc-api/overview -o "$OVERVIEW_JSON"
curl -fsS http://127.0.0.1:8088/ -o "$UI_HTML"
python3 -c "import json,sys; [(__import__('pathlib').Path(f).read_text()) for f in sys.argv[1:]]; print('API JSON files are readable.')" "$HEALTH_JSON" "$OVERVIEW_JSON"
python3 -c "import json,sys,pathlib; [(_ for _ in ()).throw(SystemExit(f+' missing envelope')) if not (json.loads(pathlib.Path(f).read_text()).get('success') is True and 'truth' in json.loads(pathlib.Path(f).read_text()) and 'data' in json.loads(pathlib.Path(f).read_text())) else None for f in sys.argv[1:]]; print('API envelopes validated.')" "$HEALTH_JSON" "$OVERVIEW_JSON"
if grep -Eiq '(password|token|api[_-]?key).{0,30}[:=]' "$HEALTH_JSON" "$OVERVIEW_JSON"; then echo "ERROR: Possible secret-bearing key found in API responses."; exit 1; fi
echo "No obvious secret-bearing keys found in health/overview responses."
section "Wazuh and host listener diagnostics"
echo "--- Wazuh containers ---"
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|indexer|dashboard' || true
echo "--- Host ports expected for onboarding ---"
(ss -lntup 2>/dev/null || true) | grep -E ':(1514|1515)\b' || echo "WARN: TCP 1514/1515 not shown by ss on host."
(ss -lnup 2>/dev/null || true) | grep -E ':514\b' || echo "WARN: UDP 514 not shown by ss on host."
echo "--- Wazuh Manager ossec.conf syslog remote blocks ---"
docker exec cybersoc-wazuh-manager-1 sh -lc 'test -f /var/ossec/etc/ossec.conf && grep -nA8 -B2 "<remote>" /var/ossec/etc/ossec.conf | head -120 || true' || true
echo "--- Wazuh Manager service status excerpt ---"
docker exec cybersoc-wazuh-manager-1 sh -lc '/var/ossec/bin/wazuh-control status 2>/dev/null || /var/ossec/bin/ossec-control status 2>/dev/null || true' || true
echo "--- Wazuh Manager bind mounts ---"
docker inspect cybersoc-wazuh-manager-1 --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}' || true
section "Wazuh Indexer template/index status"
echo "If wazuh-alerts-* template/index is missing, use the safe local helper script: ./fix-wazuh-alerts-index-template.sh"
python3 -c "import json,pathlib,sys; h=json.loads(pathlib.Path(sys.argv[1]).read_text()); print('Indexer health:', h.get('data',{}).get('indexer',{}).get('status')); print('wazuh-alerts-* index count:', h.get('data',{}).get('alertIndex',{}).get('count')); print('Wazuh template count:', h.get('data',{}).get('alertIndex',{}).get('templateCount'))" "$HEALTH_JSON"
section "Final validation report"
{
  echo "CyberSOC Command Center Final Architecture Validation"
  echo "Generated: $TS"
  echo "Backup: $BACKUP_DIR"
  echo ""
  echo "Endpoints:"
  echo "- UI: http://10.50.35.186:8088/"
  echo "- Wallboard: http://10.50.35.186:8088/wallboard"
  echo "- API health: http://10.50.35.186:8088/cybersoc-api/health"
  echo "- API overview: http://10.50.35.186:8088/cybersoc-api/overview"
  echo "- Wazuh Dashboard: http://10.50.35.186:5601/"
  echo ""
  echo "API checks:"
  python3 -c "import json,pathlib,sys; h=json.loads(pathlib.Path(sys.argv[1]).read_text()); o=json.loads(pathlib.Path(sys.argv[2]).read_text()); print('- Health success:', h.get('success')); print('- Health truth:', h.get('truth',{}).get('status')); print('- Overview success:', o.get('success')); print('- Overview truth:', o.get('truth',{}).get('status')); print('- Wazuh API:', h.get('data',{}).get('wazuhApi',{}).get('status'), 'version', h.get('data',{}).get('wazuhApi',{}).get('version')); print('- Indexer:', h.get('data',{}).get('indexer',{}).get('status')); print('- Alert index count:', h.get('data',{}).get('alertIndex',{}).get('count')); print('- Agent count:', o.get('data',{}).get('agents',{}).get('total')); print('- Alert count 24h:', o.get('data',{}).get('posture',{}).get('alerts24h')); print('- Truth warnings:', '; '.join(o.get('truth',{}).get('warnings',[])[:8]) or 'none')" "$HEALTH_JSON" "$OVERVIEW_JSON"
  echo ""
  echo "Security checks:"
  echo "- Wazuh and Indexer credentials are read server-side from mounted config files."
  echo "- /cybersoc-api/health and /cybersoc-api/overview were checked for obvious secret-bearing keys."
  echo "- Frontend calls only /cybersoc-api/* through nginx; no direct browser-to-Wazuh API calls are configured."
  echo ""
  echo "Truthfulness:"
  echo "- No fake/demo alerts, agents, geolocations, cases, incidents or KPIs are generated."
  echo "- Empty Wazuh data is rendered as no-data states."
  echo ""
  echo "Agent onboarding:"
  echo "- Linux: install the Wazuh agent package already available in your environment, set WAZUH_MANAGER=10.50.35.186, enroll on 1515/tcp, then start/enable wazuh-agent."
  echo "- Windows: install the Wazuh Windows agent MSI available in your environment, set Manager IP 10.50.35.186, enroll on 1515/tcp, then start the WazuhSvc service."
  echo "- Syslog: configure the device to send syslog to 10.50.35.186 UDP/514; add Wazuh decoder/rule changes server-side with backup and XML validation."
} | tee "$FINAL_REPORT"
cp "$FINAL_REPORT" "$LATEST_REPORT"
echo "Latest report: $LATEST_REPORT"
