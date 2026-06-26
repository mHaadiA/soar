#!/usr/bin/env bash
set -u

BASE_URL="${BASE_URL:-http://127.0.0.1}"
ARTIFACT_DIR="${ARTIFACT_DIR:-audit-artifacts}"
JSON_OUT="$ARTIFACT_DIR/api-matrix.json"
MD_OUT="$ARTIFACT_DIR/api-matrix.md"
TMP_DIR="$(mktemp -d)"

mkdir -p "$ARTIFACT_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT

ENDPOINTS=(
  "/health"
  "/api/health"
  "/api/me"
  "/api/integrations/status"
  "/api/soc/integrations/registry"
  "/api/soc/source-health"
  "/api/soc/digital-twin"
  "/api/soc/performance"
  "/api/soc/geolocation/status"
  "/api/soc/attack-map"
  "/api/alerts"
  "/api/incidents"
  "/api/cases"
  "/api/investigations"
  "/api/assets"
  "/api/assets/summary"
  "/api/log-sources"
  "/api/parser-quality"
  "/api/data-quality"
  "/api/wazuh/summary"
  "/api/wazuh/agents"
  "/api/wazuh/alerts"
  "/api/wazuh/sca"
  "/api/wazuh/vulnerabilities"
  "/api/wazuh/fim"
  "/api/wazuh/mitre"
  "/api/wazuh/active-response"
  "/api/thehive/status"
  "/api/misp/status"
  "/api/cortex/status"
  "/api/prometheus/status"
  "/api/syslog/status"
)

printf '' > "$TMP_DIR/results.ndjson"

for endpoint in "${ENDPOINTS[@]}"; do
  body="$TMP_DIR/body.$(echo "$endpoint" | tr '/?' '__').txt"
  headers="$TMP_DIR/headers.$(echo "$endpoint" | tr '/?' '__').txt"
  curl_status="$(curl -skS -D "$headers" -o "$body" -w '%{http_code}' "$BASE_URL$endpoint" 2>"$TMP_DIR/curl.err" || true)"
  content_type="$(awk 'BEGIN{IGNORECASE=1} /^content-type:/ {sub(/\r$/, ""); print substr($0, index($0, ":") + 2)}' "$headers" | tail -1)"
  node - "$endpoint" "$BASE_URL$endpoint" "$curl_status" "$content_type" "$body" >> "$TMP_DIR/results.ndjson" <<'NODE'
const fs = require('fs');
const [endpoint, url, statusRaw, contentType, bodyPath] = process.argv.slice(2);
const body = fs.existsSync(bodyPath) ? fs.readFileSync(bodyPath, 'utf8') : '';
let parsed = null;
let validJson = false;
try {
  parsed = JSON.parse(body);
  validJson = true;
} catch (_) {}

const status = Number(statusRaw) || 0;
const isApi = endpoint.startsWith('/api') || endpoint === '/health';
const isHtml = /^\s*<!doctype html/i.test(body) || /^\s*<html/i.test(body) || /text\/html/i.test(contentType || '');
const rawStack = /at\s+\S+\s+\(|Traceback \(most recent call last\)|Sequelize|Knex|PostgreSQL.*error/i.test(body);
const emptyBody = body.trim().length === 0;
const acceptableAuth = endpoint === '/api/me' && status === 401 && validJson;
const pass = !emptyBody && !isHtml && !rawStack && validJson && ((status >= 200 && status < 300) || acceptableAuth);
const envelope = validJson && parsed && typeof parsed === 'object' && ('status' in parsed || 'success' in parsed || 'data' in parsed);
const data = parsed && typeof parsed === 'object' ? parsed.data : undefined;
const freshness = parsed?.freshness || parsed?.dataFreshness || data?.freshness || null;
const dataSources = parsed?.data_sources || parsed?.dataSources || parsed?.sourceViews || data?.data_sources || [];
const warnings = parsed?.warnings || data?.warnings || [];
let responseShape = 'unknown';
if (Array.isArray(parsed)) responseShape = 'array';
else if (parsed && typeof parsed === 'object') responseShape = Object.keys(parsed).slice(0, 12).join(',');
const failReasons = [];
if (emptyBody) failReasons.push('empty body');
if (isHtml) failReasons.push('HTML returned where JSON is expected');
if (!validJson) failReasons.push('invalid JSON');
if (status < 200 || status >= 300) failReasons.push(`HTTP ${status}`);
if (rawStack) failReasons.push('raw stack/error details detected');
if (!envelope && isApi) failReasons.push('missing stable envelope fields');
const frontendConsumed = [
  '/api/health',
  '/api/integrations/status',
  '/api/soc/source-health',
  '/api/soc/digital-twin',
  '/api/soc/performance',
  '/api/soc/geolocation/status',
  '/api/soc/attack-map',
  '/api/alerts',
  '/api/incidents',
  '/api/assets',
  '/api/assets/summary',
  '/api/log-sources',
  '/api/parser-quality',
  '/api/data-quality',
  '/api/wazuh/summary',
  '/api/wazuh/agents'
].includes(endpoint);

process.stdout.write(JSON.stringify({
  endpoint,
  url,
  http_status: status,
  content_type: contentType || null,
  valid_json: validJson,
  response_shape: responseShape,
  envelope,
  freshness,
  data_sources: dataSources,
  warnings,
  frontend_consumes: frontendConsumed,
  pass,
  result: pass ? 'pass' : 'fail',
  reason: pass ? null : failReasons.join('; '),
  body_bytes: Buffer.byteLength(body)
}) + '\n');
NODE
done

node - "$TMP_DIR/results.ndjson" "$JSON_OUT" "$MD_OUT" <<'NODE'
const fs = require('fs');
const [ndjsonPath, jsonOut, mdOut] = process.argv.slice(2);
const rows = fs.readFileSync(ndjsonPath, 'utf8')
  .split(/\n/)
  .filter(Boolean)
  .map((line) => JSON.parse(line));
fs.writeFileSync(jsonOut, JSON.stringify({
  generated_at: new Date().toISOString(),
  base_url: process.env.BASE_URL || 'http://127.0.0.1',
  total: rows.length,
  passed: rows.filter((row) => row.pass).length,
  failed: rows.filter((row) => !row.pass).length,
  endpoints: rows
}, null, 2));

const lines = [
  '# API Health Matrix',
  '',
  `Generated: ${new Date().toISOString()}`,
  '',
  '| Endpoint | HTTP | JSON | Envelope | Freshness | Sources | Warnings | Result | Reason |',
  '| --- | ---: | --- | --- | --- | --- | --- | --- | --- |'
];
for (const row of rows) {
  const freshness = row.freshness?.state || row.freshness?.status || '';
  const sources = Array.isArray(row.data_sources) ? row.data_sources.join(', ') : '';
  const warnings = Array.isArray(row.warnings) ? row.warnings.join('<br>') : '';
  lines.push(`| \`${row.endpoint}\` | ${row.http_status} | ${row.valid_json ? 'yes' : 'no'} | ${row.envelope ? 'yes' : 'no'} | ${freshness} | ${sources || 'none'} | ${warnings || 'none'} | ${row.result} | ${row.reason || ''} |`);
}
fs.writeFileSync(mdOut, `${lines.join('\n')}\n`);
console.log(JSON.stringify({ total: rows.length, passed: rows.filter((row) => row.pass).length, failed: rows.filter((row) => !row.pass).length }, null, 2));
NODE
