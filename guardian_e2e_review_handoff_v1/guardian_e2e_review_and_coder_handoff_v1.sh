#!/usr/bin/env bash
set -Eeuo pipefail

BASE="${BASE:-/opt/siem-soar/runtime}"
APP_DIR="$BASE/soc/dashboard/app"
REPORT_DIR="$BASE/reports"
DOC_DIR="$BASE/docs"
RELEASE_DIR="$BASE/release"
OUT_ROOT="$REPORT_DIR/guardian_e2e_review_handoff"
STAMP="$(date +%F_%H%M%S)"
OUT="$OUT_ROOT/$STAMP"
EVID="$OUT/evidence"
DOCS="$OUT/docs"
MATRIX="$OUT/guardian_e2e_matrix_$STAMP.csv"
FINDINGS="$OUT/guardian_e2e_findings_$STAMP.csv"
REPORT="$REPORT_DIR/guardian_e2e_review_handoff_v1_$STAMP.txt"
ARCH="$DOCS/GUARDIAN_COMPLETE_ARCHITECTURE_AND_CODER_HANDOFF_$STAMP.md"
CODER="$DOCS/GUARDIAN_CODER_STARTER_GUIDE_$STAMP.md"
FEATURES="$DOCS/GUARDIAN_FEATURE_AND_WORKFLOW_CATALOG_$STAMP.md"
ARCHIVE="$BASE/deployment_packages/guardian_e2e_review_handoff_$STAMP.tar.gz"
SHA="$ARCHIVE.sha256"
BASE_URL="${BASE_URL:-https://127.0.0.1:54321}"

mkdir -p "$OUT" "$EVID" "$DOCS" "$REPORT_DIR" "$BASE/deployment_packages" "$RELEASE_DIR"
touch "$REPORT"
log(){ echo "$*" | tee -a "$REPORT"; }

echo "name,type,url,http_code,elapsed_seconds,status,severity,reason,evidence_file" > "$MATRIX"
echo "severity,name,type,url,reason,evidence_file" > "$FINDINGS"

add_result(){
  local name="$1" type="$2" url="$3" code="$4" elapsed="$5" status="$6" sev="$7" reason="$8" file="$9"
  printf '"%s","%s","%s","%s","%s","%s","%s","%s","%s"\n' "$name" "$type" "$url" "$code" "$elapsed" "$status" "$sev" "$reason" "$file" >> "$MATRIX"
  if [[ "$status" != "pass" ]]; then
    printf '"%s","%s","%s","%s","%s","%s"\n' "$sev" "$name" "$type" "$url" "$reason" "$file" >> "$FINDINGS"
  fi
}

check_http(){
  local name="$1" type="$2" path="$3" marker="${4:-}" expect="${5:-200}"
  local url="$BASE_URL$path" out="$EVID/$name.out" meta="$EVID/$name.meta"
  local code elapsed status sev reason
  curl -ks --max-time 18 -o "$out" -w "%{http_code} %{time_total}" "$url" > "$meta" || true
  code="$(awk '{print $1}' "$meta" 2>/dev/null || echo 000)"
  elapsed="$(awk '{print $2}' "$meta" 2>/dev/null || echo 999)"
  status="pass"; sev=""; reason=""
  if [[ "$code" != "$expect" && "$code" != "302" ]]; then status="fail"; sev="high"; reason="Unexpected HTTP $code"; fi
  if [[ "$status" == "pass" && "$type" == "api" ]] && ! python3 -m json.tool "$out" >/dev/null 2>&1; then status="fail"; sev="high"; reason="Invalid JSON"; fi
  if [[ "$status" == "pass" && -n "$marker" ]] && ! grep -qi "$marker" "$out"; then status="warn"; sev="medium"; reason="Marker missing: $marker"; fi
  if [[ "$status" == "pass" ]]; then
    python3 - "$elapsed" <<'PY' >/tmp/g_elapsed.txt
import sys
e=float(sys.argv[1])
print("warn medium Slow over 3s" if e>3 else "pass none ok")
PY
    read -r st sv rs < /tmp/g_elapsed.txt || true
    if [[ "$st" == "warn" ]]; then status="warn"; sev="$sv"; reason="$rs"; fi
  fi
  log "$name | $type | $path | HTTP=$code | ${elapsed}s | $status | $reason"
  add_result "$name" "$type" "$path" "$code" "$elapsed" "$status" "$sev" "$reason" "$out"
}

log "============================================================"
log "GUARDIAN END-TO-END REVIEW AND CODER HANDOFF V1"
log "============================================================"
log "Started: $(date -Is)"
log "Base URL: $BASE_URL"
log "Output: $OUT"

log "=== 1. Environment ==="
{
  echo "Date: $(date -Is)"
  echo "Base: $BASE"
  echo
  df -h / /opt 2>/dev/null || df -h /
  echo
  free -h || true
  echo
  for svc in nginx soc-dashboard guardian-integrations-v5 postgresql elasticsearch logstash filebeat kafka redis-server; do
    echo -n "$svc: "; systemctl is-active "$svc" 2>/dev/null || true
  done
  echo
  ss -lntup 2>/dev/null | egrep ':(54321|8099|8096|8097|8098|9200|5432|6379|9092)\b' || true
} | tee "$EVID/environment_snapshot.txt" | tee -a "$REPORT"

log "=== 2. Syntax and inventory ==="
if [[ -f "$APP_DIR/main.py" ]]; then python3 -m py_compile "$APP_DIR/main.py" | tee -a "$REPORT"; fi
find "$APP_DIR" -maxdepth 1 -name 'guardian_*.py' -type f | sort > "$EVID/guardian_module_files.txt" || true
while read -r f; do [[ -f "$f" ]] && python3 -m py_compile "$f" || true; done < "$EVID/guardian_module_files.txt"
find "$APP_DIR/templates" -maxdepth 1 -type f 2>/dev/null | sort > "$EVID/template_inventory.txt" || true
find "$APP_DIR/static/ui" -maxdepth 3 -type f 2>/dev/null | sort > "$EVID/static_ui_inventory.txt" || true
find "$BASE/tenants/default" -maxdepth 4 -type f 2>/dev/null | sort > "$EVID/tenant_data_inventory.txt" || true

log "=== 3. Page checks ==="
check_http root page "/" ""
check_http login page "/login" ""
check_http dashboard page "/dashboard" "Dashboard"
check_http guardian page "/soc/autonomous" "Guardian"
check_http alerts page "/soc/alerts" "Alert"
check_http assets page "/soc/assets" "Asset"
check_http cases page "/soc/cases" "Case"
check_http response page "/soc/response" "Response"
check_http topology page "/soc/topology" "Topology"
check_http grc page "/soc/grc" "GRC"
check_http integrations page "/soc/integrations" "Integration"
check_http copilot page "/soc/copilot" "Copilot"
check_http help page "/soc/help" "Help"
check_http admin_settings page "/soc/admin/settings" "Settings"

log "=== 4. API checks ==="
check_http api_telemetry api "/api/soc/telemetry/fast-status" "status"
check_http api_guardian api "/api/soc/guardian/summary" "status"
check_http api_dashboard api "/api/soc/dashboard/summary" "status"
check_http api_alerts_console api "/api/soc/alerts/console-v3?limit=20" "status"
check_http api_alerts_recent api "/api/soc/alerts/recent?limit=20" "status"
check_http api_assets api "/api/soc/assets-v2/list?limit=20" "status"
check_http api_asset_vuln api "/api/soc/asset-vulnerability-v2/status" "status"
check_http api_topology_summary api "/api/soc/topology/summary" "status"
check_http api_topology_graph api "/api/soc/topology/graph?limit=50&edge_limit=50" "status"
check_http api_integrations_overview api "/api/soc/integrations-v2/overview" "status"
check_http api_integrations_connectors api "/api/soc/integrations-v2/connectors" "status"
check_http api_integrations_listeners api "/api/soc/integrations-v2/listeners" "status"
check_http api_grc_v1 api "/api/soc/grc-v1/summary" "status"
check_http api_grc_v2 api "/api/soc/grc-v2/summary" "status"
check_http api_copilot api "/api/soc/copilot-v2/context" "status"
check_http api_help api "/api/soc/help-v2" "status"
check_http api_settings api "/api/soc/admin/settings/current" "status"

log "=== 5. Optional commercial audit ==="
if [[ -x "$BASE/commercial_full_audit_v2.sh" ]]; then
  APP_USER="${APP_USER:-admin}" APP_PASS="${APP_PASS:-admin123}" bash "$BASE/commercial_full_audit_v2.sh" | tee "$EVID/commercial_audit_run.txt" | tee -a "$REPORT" || true
else
  log "[WARN] commercial_full_audit_v2.sh not found"
fi

log "=== 6. Generate coder documentation ==="
PASS_COUNT="$(awk -F, 'NR>1 && $6=="\"pass\"" {c++} END{print c+0}' "$MATRIX")"
WARN_COUNT="$(awk -F, 'NR>1 && $6=="\"warn\"" {c++} END{print c+0}' "$MATRIX")"
FAIL_COUNT="$(awk -F, 'NR>1 && $6=="\"fail\"" {c++} END{print c+0}' "$MATRIX")"
TOTAL_COUNT="$(($(wc -l < "$MATRIX")-1))"

cat > "$ARCH" <<DOC
# Guardian Command Center Complete Architecture and Coder Handoff

Generated: $(date -Is)

## Automated review summary

| Metric | Count |
|---|---:|
| Total checks | $TOTAL_COUNT |
| Passed | $PASS_COUNT |
| Warnings | $WARN_COUNT |
| Failed | $FAIL_COUNT |

## Runtime architecture

\`\`\`text
Browser
  |
  | HTTPS :54321
  v
Nginx reverse proxy
  |
  | HTTP :8099
  v
FastAPI/Uvicorn dashboard app
  |
  +-- /opt/siem-soar/runtime/soc/dashboard/app/main.py
  +-- /opt/siem-soar/runtime/soc/dashboard/app/guardian_*.py
  +-- /opt/siem-soar/runtime/soc/dashboard/app/templates/
  +-- /opt/siem-soar/runtime/soc/dashboard/app/static/ui/
  +-- Tenant stores: /opt/siem-soar/runtime/tenants/default/
  +-- Integration data: /opt/siem-soar/runtime/integration_hub_v2/data/
  +-- Reports/docs/release/backups/deployment_packages
\`\`\`

## Main modules

| Module | Route | Main API | Purpose |
|---|---|---|---|
| Guardian Command Center | \`/soc/autonomous\` | \`/api/soc/guardian/summary\` | Command-plane posture, priorities and navigation |
| Dashboard | \`/dashboard\` | \`/api/soc/telemetry/fast-status\` | Executive and operational KPIs |
| Alert Console | \`/soc/alerts\` | \`/api/soc/alerts/console-v3\` | Alert triage, evidence, MITRE, related alerts and response recommendation |
| Assets | \`/soc/assets\` | \`/api/soc/assets-v2/list\` | Asset inventory, baseline, vulnerability evidence and agent actions |
| Cases | \`/soc/cases\` | varies | Incident investigation lifecycle |
| Response Ledger | \`/soc/response\` | varies | Approved response actions and audit trail |
| Topology | \`/soc/topology\` | \`/api/soc/topology/summary\` | Digital twin and asset/service context |
| Integrations | \`/soc/integrations\` | \`/api/soc/integrations-v2/overview\` | Connectors, listeners, parsers, test/setup |
| GRC | \`/soc/grc\` | \`/api/soc/grc-v1/summary\` | Framework registry, evidence mapping, risks and audit readiness |
| SOC Copilot | \`/soc/copilot\` | \`/api/soc/copilot-v2/context\` | Grounded local assistant |
| Help | \`/soc/help\` | \`/api/soc/help-v2\` | Operating manual |
| Admin Settings | \`/soc/admin/settings\` | \`/api/soc/admin/settings/current\` | Settings and supportability |

## Lifecycles

### Alert lifecycle
Ingest event -> Normalize -> Correlate/enrich -> Alert Console -> Triage -> Link/open case -> Approve response -> Response ledger -> Close with reason -> Map evidence to GRC.

### Asset lifecycle
Discover/import asset -> Enrich inventory -> Assign owner/criticality -> Baseline -> Scan/import vulnerabilities -> Monitor availability -> Agent/action -> Audit history.

### Case lifecycle
Create case -> Assign owner -> Add alerts/evidence -> Investigate -> Decide response -> Execute approved action -> Record timeline -> Close.

### Integration lifecycle
Create connector/listener -> Configure parser -> Test ingestion -> Normalize events -> Monitor health -> Tune -> Disable/archive.

### GRC lifecycle
Select framework -> Define scope -> Map controls -> Attach evidence -> Register risks/exceptions -> Review readiness -> Generate audit pack -> Independent assurance.

## Production readiness gaps

- Independent application security audit.
- SAST, DAST, dependency scan and secrets scan.
- Full RBAC enforcement on every write/destructive action.
- Tenant isolation verification.
- Clean-VM installer validation.
- Backup/restore and rollback validation.
- HA/DR architecture and RPO/RTO validation.
- Append-only/WORM audit evidence.
- Named users, MFA, password policy and secrets management.
- Customer-specific compliance evidence mapping.

## Evidence files

- Matrix CSV: \`$MATRIX\`
- Findings CSV: \`$FINDINGS\`
- Evidence directory: \`$EVID\`
DOC

cat > "$CODER" <<DOC
# Guardian Coder Starter Guide

Generated: $(date -Is)

## Start here

\`\`\`bash
cd /opt/siem-soar/runtime
systemctl status soc-dashboard.service --no-pager
systemctl status nginx.service --no-pager
curl -ks https://127.0.0.1:54321/api/soc/telemetry/fast-status | python3 -m json.tool
\`\`\`

## Main code locations

\`\`\`text
/opt/siem-soar/runtime/soc/dashboard/app/main.py
/opt/siem-soar/runtime/soc/dashboard/app/guardian_*.py
/opt/siem-soar/runtime/soc/dashboard/app/templates/
/opt/siem-soar/runtime/soc/dashboard/app/static/ui/
\`\`\`

## Safe change procedure

1. Backup \`main.py\` and edited module.
2. Add new code as \`guardian_<feature>_vN.py\`.
3. Register with a marked block in \`main.py\`.
4. Keep APIs bounded and fast.
5. Run:
   \`\`\`bash
   python3 -m py_compile /opt/siem-soar/runtime/soc/dashboard/app/main.py
   python3 -m py_compile /opt/siem-soar/runtime/soc/dashboard/app/guardian_*.py
   sudo systemctl restart soc-dashboard.service
   \`\`\`
6. Re-run this E2E review.
7. Run commercial audit.

## Non-negotiable rules

- Do not represent fake/demo data as live.
- Every API must return valid JSON.
- Every page must remain responsive.
- Label bounded, stale, inferred, configured, imported and missing data.
- GRC configuration is not compliance certification.
- Vulnerability data must come from scanner/imported evidence.
- Destructive actions require RBAC enforcement before production.
DOC

cat > "$FEATURES" <<DOC
# Guardian Feature and Workflow Catalog

Generated: $(date -Is)

## Verified surface

See \`$MATRIX\`.

## Findings

See \`$FINDINGS\`.

## Customer demo flow

1. Login.
2. Dashboard.
3. Guardian Command Center.
4. Alert Console.
5. Cases and Response Ledger.
6. Assets and vulnerabilities.
7. Topology.
8. Integrations.
9. GRC.
10. Admin Settings and Help.
11. Known limitations and production roadmap.
DOC

cat > "$OUT/README.md" <<DOC
# Guardian E2E Review and Coder Handoff

Generated: $(date -Is)

## Summary

- Total checks: $TOTAL_COUNT
- Passed: $PASS_COUNT
- Warnings: $WARN_COUNT
- Failed: $FAIL_COUNT

## Key files

- \`$ARCH\`
- \`$CODER\`
- \`$FEATURES\`
- \`$MATRIX\`
- \`$FINDINGS\`
- \`$EVID\`

## Re-run

\`\`\`bash
sudo APP_USER='admin' APP_PASS='admin123' bash $BASE/guardian_e2e_review_and_coder_handoff_v1.sh
\`\`\`
DOC

cp -a "$0" "$BASE/guardian_e2e_review_and_coder_handoff_v1.sh" 2>/dev/null || true
cp -a "$REPORT" "$OUT/"
tar -C "$OUT_ROOT" -czf "$ARCHIVE" "$STAMP"
sha256sum "$ARCHIVE" > "$SHA"

log "[DONE]"
log "Output: $OUT"
log "Architecture/coder handoff: $ARCH"
log "Coder guide: $CODER"
log "Feature catalog: $FEATURES"
log "Matrix: $MATRIX"
log "Findings: $FINDINGS"
log "Archive: $ARCHIVE"
log "SHA256: $SHA"

if awk -F, 'NR>1 && $6=="\"fail\"" && $1!="\"medium\"" {bad=1} END{exit bad?0:1}' "$FINDINGS" 2>/dev/null; then
  exit 1
fi
