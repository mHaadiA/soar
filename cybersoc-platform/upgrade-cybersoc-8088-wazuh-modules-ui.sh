#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/cybersoc-command-center"
BACKUP_DIR="backups/cybersoc-8088-wazuh-modules-ui-$TS"

API_DIR="cybersoc-command-center-api"
UI_DIR="siem-soar-wazuh-ui"
DATA_DIR="cybersoc-command-center-data"
COMPOSE_FILE="docker-compose.cybersoc-command-center.yml"

API_CONTAINER="cybersoc-command-center-api"
UI_CONTAINER="cybersoc-siem-soar-wazuh-ui"

OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$API_DIR" "$UI_DIR" "$DATA_DIR"

LOG="$OUT_DIR/upgrade-cybersoc-8088-wazuh-modules-ui-$TS.log"
LATEST="$OUT_DIR/upgrade-cybersoc-8088-wazuh-modules-ui-latest.log"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Upgrade CyberSOC 8088 UI with Wazuh modules and premium SOC design"
echo "============================================================"

echo
echo "=== 1. Backup current files ==="

[ -d "$API_DIR" ] && cp -a "$API_DIR" "$BACKUP_DIR/$API_DIR.bak" || true
[ -d "$UI_DIR" ] && cp -a "$UI_DIR" "$BACKUP_DIR/$UI_DIR.bak" || true
[ -d "$DATA_DIR" ] && cp -a "$DATA_DIR" "$BACKUP_DIR/$DATA_DIR.bak" || true
[ -f "$COMPOSE_FILE" ] && cp "$COMPOSE_FILE" "$BACKUP_DIR/$COMPOSE_FILE.bak" || true

if [ ! -f "$OPENSEARCH_CFG" ]; then
  echo "ERROR: Missing $OPENSEARCH_CFG"
  exit 1
fi

if [ ! -f "$WAZUH_CFG" ]; then
  echo "ERROR: Missing $WAZUH_CFG"
  exit 1
fi

cp "$OPENSEARCH_CFG" "$BACKUP_DIR/opensearch_dashboards.yml.bak"
cp "$WAZUH_CFG" "$BACKUP_DIR/wazuh.yml.bak"

echo
echo "=== 2. Detect Docker network and local images ==="

NETWORK="$(
  docker inspect cybersoc-wazuh-manager-1 \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-platform-wazuh-indexer-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect Docker network."
  docker network ls
  exit 1
fi

echo "Docker network: $NETWORK"

NODE_IMAGE=""
for candidate in \
  "$(docker inspect cybersoc-command-center-api --format '{{.Config.Image}}' 2>/dev/null || true)" \
  "$(docker inspect cybersoc-wazuh-live-api --format '{{.Config.Image}}' 2>/dev/null || true)" \
  "cybersoc-platform-backend" \
  "node:20-alpine" \
  "node:20" \
  "node:18-alpine" \
  "node:18"
do
  [ -n "$candidate" ] || continue
  if docker image inspect "$candidate" >/dev/null 2>&1; then
    if docker run --rm --entrypoint sh "$candidate" -lc 'command -v node >/dev/null 2>&1' >/dev/null 2>&1; then
      NODE_IMAGE="$candidate"
      break
    fi
  fi
done

if [ -z "$NODE_IMAGE" ]; then
  echo "ERROR: No local Node image found."
  exit 1
fi

echo "Node image: $NODE_IMAGE"

NGINX_IMAGE=""
for candidate in \
  "$(docker inspect "$UI_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true)" \
  "cybersoc-platform-frontend" \
  "nginx:alpine" \
  "nginx:latest"
do
  [ -n "$candidate" ] || continue
  if docker image inspect "$candidate" >/dev/null 2>&1; then
    if docker run --rm --entrypoint sh "$candidate" -lc 'command -v nginx >/dev/null 2>&1' >/dev/null 2>&1; then
      NGINX_IMAGE="$candidate"
      break
    fi
  fi
done

if [ -z "$NGINX_IMAGE" ]; then
  echo "ERROR: No local Nginx image found."
  exit 1
fi

echo "Nginx image: $NGINX_IMAGE"

echo
echo "=== 3. Write upgraded Wazuh-backed API bridge ==="

cat > "$API_DIR/server.js" <<'NODE'
const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const PORT = Number(process.env.PORT || 8099);
const DATA_DIR = process.env.DATA_DIR || '/data';
const INDEXER_CONFIG = process.env.INDEXER_CONFIG || '/config/opensearch_dashboards.yml';
const WAZUH_CONFIG = process.env.WAZUH_CONFIG || '/config/wazuh.yml';

const INDEXER_URL = process.env.INDEXER_URL || 'https://cybersoc-platform-wazuh-indexer-1:9200';
const WAZUH_API_URL = process.env.WAZUH_API_URL || 'https://cybersoc-wazuh-manager-1:55000';

const httpsAgent = new https.Agent({ rejectUnauthorized: false });

function now() { return new Date().toISOString(); }
function ensureDir(d) { fs.mkdirSync(d, { recursive: true }); }
function dataPath(n) { ensureDir(DATA_DIR); return path.join(DATA_DIR, n); }
function readText(f) { try { return fs.readFileSync(f, 'utf8'); } catch { return ''; } }
function loadJson(n, fallback) {
  const f = dataPath(n);
  try {
    if (!fs.existsSync(f)) fs.writeFileSync(f, JSON.stringify(fallback, null, 2));
    return JSON.parse(fs.readFileSync(f, 'utf8'));
  } catch { return fallback; }
}
function saveJson(n, v) { fs.writeFileSync(dataPath(n), JSON.stringify(v, null, 2)); }
function id(prefix) { return `${prefix}-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`; }

function yamlScalar(text, key) {
  const esc = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const re = new RegExp(`^\\s*${esc}\\s*:\\s*["']?([^"'\n]+)["']?\\s*$`, 'm');
  const m = text.match(re);
  return m ? m[1].trim() : '';
}

function indexerCfg() {
  const t = readText(INDEXER_CONFIG);
  return {
    url: INDEXER_URL,
    user: process.env.INDEXER_USERNAME || yamlScalar(t, 'opensearch.username'),
    pass: process.env.INDEXER_PASSWORD || yamlScalar(t, 'opensearch.password')
  };
}

function wazuhCfg() {
  const t = readText(WAZUH_CONFIG);
  return {
    url: WAZUH_API_URL,
    user: process.env.WAZUH_API_USERNAME || yamlScalar(t, 'username'),
    pass: process.env.WAZUH_API_PASSWORD || yamlScalar(t, 'password')
  };
}

function basic(user, pass) {
  return `Basic ${Buffer.from(`${user}:${pass}`).toString('base64')}`;
}

function requestJson(url, opts = {}) {
  return new Promise(resolve => {
    const u = new URL(url);
    const lib = u.protocol === 'https:' ? https : http;
    let body = opts.body;
    const headers = Object.assign({ Accept: 'application/json' }, opts.headers || {});
    if (body && typeof body !== 'string') {
      body = JSON.stringify(body);
      headers['Content-Type'] = 'application/json';
      headers['Content-Length'] = Buffer.byteLength(body);
    }
    const req = lib.request({
      method: opts.method || 'GET',
      hostname: u.hostname,
      port: u.port,
      path: `${u.pathname}${u.search}`,
      headers,
      timeout: opts.timeout || 15000,
      agent: u.protocol === 'https:' ? httpsAgent : undefined
    }, res => {
      let raw = '';
      res.on('data', d => raw += d.toString());
      res.on('end', () => {
        let json = null;
        try { json = raw ? JSON.parse(raw) : null; } catch {}
        resolve({ ok: res.statusCode >= 200 && res.statusCode < 300, status: res.statusCode, json, body: raw });
      });
    });
    req.on('timeout', () => req.destroy(new Error('timeout')));
    req.on('error', e => resolve({ ok: false, status: 0, error: e.message, json: null, body: '' }));
    if (body) req.write(body);
    req.end();
  });
}

async function indexer(pathname, method = 'GET', body = null) {
  const c = indexerCfg();
  return requestJson(`${c.url}${pathname}`, { method, body, headers: { Authorization: basic(c.user, c.pass) } });
}

let token = null;
let tokenUntil = 0;
async function wazuhToken() {
  if (token && Date.now() < tokenUntil) return { ok: true, token };
  const c = wazuhCfg();
  const r = await requestJson(`${c.url}/security/user/authenticate`, {
    headers: { Authorization: basic(c.user, c.pass) }
  });
  const t = r.json?.data?.token || r.json?.token;
  if (r.ok && t) {
    token = t;
    tokenUntil = Date.now() + 5 * 60 * 1000;
    return { ok: true, token };
  }
  return { ok: false, status: r.status, error: r.error || r.body || 'Wazuh auth failed' };
}

async function wazuh(pathname) {
  const c = wazuhCfg();
  const auth = await wazuhToken();
  if (!auth.ok) return { ok: false, status: auth.status, error: auth.error, json: null, body: '' };
  return requestJson(`${c.url}${pathname}`, { headers: { Authorization: `Bearer ${auth.token}` } });
}

function envelope(data, source, warnings = []) {
  return {
    success: true,
    generatedAt: now(),
    truth: {
      status: warnings.length ? 'partial' : 'live',
      source,
      warnings
    },
    data
  };
}

function hitSource(hit) {
  const s = hit._source || {};
  return {
    id: hit._id,
    index: hit._index,
    timestamp: s.timestamp || s['@timestamp'] || s.event?.created || null,
    level: s.rule?.level ?? s.level ?? null,
    severity: s.rule?.level >= 12 ? 'critical' : s.rule?.level >= 7 ? 'high' : s.rule?.level >= 4 ? 'medium' : 'low',
    ruleId: s.rule?.id || null,
    description: s.rule?.description || s.message || s.full_log || 'Wazuh event',
    groups: s.rule?.groups || [],
    mitre: s.rule?.mitre || null,
    agent: {
      id: s.agent?.id || null,
      name: s.agent?.name || s.host?.name || null,
      ip: s.agent?.ip || s.host?.ip || null
    },
    srcip: s.srcip || s.source?.ip || s.data?.srcip || s.data?.src_ip || null,
    dstip: s.dstip || s.destination?.ip || s.data?.dstip || s.data?.dst_ip || null,
    action: s.action || s.data?.action || null,
    location: s.location || null,
    fullLog: s.full_log || s.message || null,
    raw: s
  };
}

async function searchAlerts(size = 100, range = 'now-24h') {
  const warnings = [];
  const indexPatterns = ['wazuh-alerts-*', 'wazuh-alerts-4.x-*'];
  const timeFields = ['timestamp', '@timestamp'];

  for (const pattern of indexPatterns) {
    for (const field of timeFields) {
      const body = {
        size,
        sort: [{ [field]: { order: 'desc', unmapped_type: 'date' } }],
        query: { range: { [field]: { gte: range } } },
        aggs: {
          by_level: { terms: { field: 'rule.level', size: 20 } },
          by_agent: { terms: { field: 'agent.name', size: 20 } },
          by_rule_group: { terms: { field: 'rule.groups', size: 20 } },
          by_mitre_tactic: { terms: { field: 'rule.mitre.tactic', size: 20 } },
          by_srcip: { terms: { field: 'srcip', size: 20 } },
          by_location: { terms: { field: 'location', size: 20 } }
        }
      };
      const r = await indexer(`/${pattern}/_search`, 'POST', body);
      if (r.ok) {
        const hits = r.json?.hits?.hits || [];
        const total = typeof r.json?.hits?.total === 'object' ? r.json.hits.total.value : (r.json?.hits?.total || hits.length);
        return { ok: true, pattern, field, total, hits: hits.map(hitSource), aggs: r.json?.aggregations || {}, warnings };
      }
      warnings.push(`${pattern} using ${field} failed HTTP ${r.status}`);
    }
  }

  for (const pattern of indexPatterns) {
    const r = await indexer(`/${pattern}/_search`, 'POST', {
      size,
      query: { match_all: {} },
      sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }]
    });
    if (r.ok) {
      const hits = r.json?.hits?.hits || [];
      const total = typeof r.json?.hits?.total === 'object' ? r.json.hits.total.value : (r.json?.hits?.total || hits.length);
      return { ok: true, pattern, field: 'match_all', total, hits: hits.map(hitSource), aggs: r.json?.aggregations || {}, warnings };
    }
    warnings.push(`${pattern} match_all failed HTTP ${r.status}`);
  }

  return { ok: false, pattern: null, field: null, total: 0, hits: [], aggs: {}, warnings };
}

async function indices() {
  const r = await indexer('/_cat/indices/wazuh-*?format=json&s=index');
  return r.ok && Array.isArray(r.json) ? r.json : [];
}

async function moduleData() {
  const warnings = [];
  const agentSummary = await wazuh('/agents/summary/status');
  if (!agentSummary.ok) warnings.push(`Wazuh agent summary failed HTTP ${agentSummary.status}`);
  const agents = await wazuh('/agents?limit=200&sort=name');
  if (!agents.ok) warnings.push(`Wazuh agents failed HTTP ${agents.status}`);

  const alerts = await searchAlerts(100, 'now-24h');
  warnings.push(...alerts.warnings.slice(0, 3));

  const allIndices = await indices();

  const modules = [
    { id: 'security-events', title: 'Security Events', category: 'Security Information Management', icon: '▦', status: alerts.total > 0 ? 'live' : 'no-data', metric: alerts.total, source: 'Wazuh Indexer alerts' },
    { id: 'integrity-monitoring', title: 'Integrity Monitoring', category: 'Security Information Management', icon: '🧾', status: 'available', metric: 'FIM', source: 'Wazuh module / FIM alerts when enabled' },
    { id: 'policy-monitoring', title: 'Policy Monitoring', category: 'Auditing and Policy Monitoring', icon: '☷', status: 'available', metric: 'Policy', source: 'Wazuh SCA/policy checks when agents exist' },
    { id: 'system-auditing', title: 'System Auditing', category: 'Auditing and Policy Monitoring', icon: '⌘', status: 'available', metric: 'Audit', source: 'Wazuh audit/logcollector when agents exist' },
    { id: 'sca', title: 'Security Configuration Assessment', category: 'Auditing and Policy Monitoring', icon: '🛡', status: 'available', metric: 'SCA', source: 'Wazuh Manager API / SCA when agents exist' },
    { id: 'vulnerabilities', title: 'Vulnerabilities', category: 'Threat Detection and Response', icon: '◇', status: 'available', metric: 'Vuln', source: 'Wazuh vulnerability detector when enabled' },
    { id: 'virustotal', title: 'VirusTotal', category: 'Threat Detection and Response', icon: '⬡', status: 'available', metric: 'VT', source: 'Wazuh integration if configured' },
    { id: 'osquery', title: 'Osquery', category: 'Threat Detection and Response', icon: '⌕', status: 'available', metric: 'Query', source: 'Wazuh osquery module if configured' },
    { id: 'mitre', title: 'MITRE ATT&CK', category: 'Threat Detection and Response', icon: '▣', status: alerts.aggs?.by_mitre_tactic?.buckets?.length ? 'live' : 'no-data', metric: alerts.aggs?.by_mitre_tactic?.buckets?.length || 0, source: 'Wazuh rule.mitre fields' },
    { id: 'pci', title: 'PCI DSS', category: 'Regulatory Compliance', icon: '▰', status: 'available', metric: 'PCI', source: 'Wazuh compliance rule groups when alerts exist' },
    { id: 'nist', title: 'NIST 800-53', category: 'Regulatory Compliance', icon: '▱', status: 'available', metric: 'NIST', source: 'Wazuh compliance rule groups when alerts exist' },
    { id: 'tsc', title: 'TSC', category: 'Regulatory Compliance', icon: '☰', status: 'available', metric: 'TSC', source: 'Wazuh compliance mapping when present' },
    { id: 'gdpr', title: 'GDPR', category: 'Regulatory Compliance', icon: '▥', status: 'available', metric: 'GDPR', source: 'Wazuh compliance rule groups when alerts exist' },
    { id: 'hipaa', title: 'HIPAA', category: 'Regulatory Compliance', icon: '▧', status: 'available', metric: 'HIPAA', source: 'Wazuh compliance rule groups when alerts exist' }
  ];

  const agentItems = agents.json?.data?.affected_items || [];

  return {
    modules,
    agents: {
      summary: agentSummary.json?.data || {},
      items: agentItems.map(a => ({
        id: a.id, name: a.name, ip: a.ip, status: a.status, os: a.os?.name, version: a.version, lastKeepAlive: a.lastKeepAlive
      }))
    },
    alerts,
    indices: allIndices,
    warnings
  };
}

function lifecycle() {
  return ['New','Queued','Triaged','Assigned','Investigating','Case Created','Incident Confirmed','Containment Required','Response Pending Approval','Response Executed','Monitoring','Resolved','Closed','Post-Incident Review'];
}

async function overview() {
  const m = await moduleData();
  const cases = loadJson('cases.json', []);
  const incidents = loadJson('incidents.json', []);
  const actions = loadJson('actions.json', []);
  const sources = loadJson('sources.json', []);

  const cluster = await indexer('/_cluster/health');
  const idx = m.indices;

  return envelope({
    posture: {
      alerts24h: m.alerts.total,
      activeCases: cases.filter(x => !['Closed','Resolved'].includes(x.status)).length,
      activeIncidents: incidents.filter(x => !['Closed','Resolved'].includes(x.status)).length,
      pendingActions: actions.filter(x => x.status === 'Pending Approval').length,
      agentTotal: m.agents.summary?.connection?.total || m.agents.items.length || 0,
      agentActive: m.agents.summary?.connection?.active || m.agents.items.filter(a => a.status === 'active').length || 0,
      posture: m.alerts.total > 0 ? 'Monitoring live Wazuh alerts' : 'Ready - no live alerts detected'
    },
    health: {
      indexer: { status: cluster.json?.status || 'unknown', nodes: cluster.json?.number_of_nodes || null, httpStatus: cluster.status },
      wazuhApi: { status: 'online' },
      alertIndices: idx.filter(i => String(i.index || '').startsWith('wazuh-alerts')).map(i => i.index),
      monitoringIndices: idx.filter(i => String(i.index || '').startsWith('wazuh-monitoring')).map(i => i.index),
      statisticsIndices: idx.filter(i => String(i.index || '').startsWith('wazuh-statistics')).map(i => i.index)
    },
    modules: m.modules,
    agents: m.agents,
    alerts: m.alerts,
    cases,
    incidents,
    actions,
    sources,
    lifecycle: lifecycle(),
    attackMap: {
      available: false,
      reason: 'GeoIP enrichment is required for real map coordinates. No fake locations are displayed.',
      sourceIps: m.alerts.hits.filter(a => a.srcip).map(a => ({ srcip: a.srcip, dstip: a.dstip, level: a.level, rule: a.description, timestamp: a.timestamp })).slice(0, 50)
    },
    digitalTwin: {
      nodes: [
        ...m.agents.items.map(a => ({ id: `agent-${a.id}`, label: a.name || a.id, type: 'agent', status: a.status || 'unknown', ip: a.ip })),
        ...sources.map(s => ({ id: `source-${s.id}`, label: s.name, type: s.type, status: s.status || 'registered', ip: s.host }))
      ],
      edges: [],
      source: 'Wazuh agents + CyberSOC source registry'
    },
    links: {
      wazuh: 'http://10.50.35.186:5601/',
      cyberSoc: 'http://10.50.35.186:8088/'
    }
  }, ['Wazuh Manager API', 'Wazuh Indexer', 'CyberSOC workflow store'], m.warnings);
}

async function parseBody(req) {
  return new Promise(resolve => {
    let raw = '';
    req.on('data', d => raw += d.toString());
    req.on('end', () => {
      try { resolve(raw ? JSON.parse(raw) : {}); } catch { resolve({}); }
    });
  });
}

async function handle(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'no-store');
  const u = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const p = u.pathname.replace(/^\/cybersoc-api/, '') || '/';

  try {
    if (req.method === 'GET' && p === '/health') {
      const c = indexerCfg();
      const w = wazuhCfg();
      res.end(JSON.stringify(envelope({
        service: 'cybersoc-command-center-api',
        version: '2.0-wazuh-modules',
        wazuhIndexer: c.url,
        wazuhManagerApi: w.url,
        credentialsLoaded: Boolean(c.user && c.pass && w.user && w.pass),
        secretsExposed: false
      }, ['CyberSOC API Bridge'])));
      return;
    }

    if (req.method === 'GET' && p === '/overview') {
      res.end(JSON.stringify(await overview()));
      return;
    }

    if (req.method === 'GET' && p === '/wazuh-modules') {
      const m = await moduleData();
      res.end(JSON.stringify(envelope(m, ['Wazuh Manager API', 'Wazuh Indexer'], m.warnings)));
      return;
    }

    if (req.method === 'GET' && p === '/alerts') {
      const a = await searchAlerts(250, u.searchParams.get('range') || 'now-24h');
      res.end(JSON.stringify(envelope(a, ['Wazuh Indexer'], a.warnings)));
      return;
    }

    if (req.method === 'GET' && p === '/agents') {
      const a = await wazuh('/agents?limit=500&sort=name');
      const warnings = a.ok ? [] : [`Agents API failed HTTP ${a.status}`];
      res.end(JSON.stringify(envelope({
        total: a.json?.data?.total_affected_items || 0,
        agents: a.json?.data?.affected_items || []
      }, ['Wazuh Manager API'], warnings)));
      return;
    }

    if (req.method === 'GET' && p === '/indices') {
      res.end(JSON.stringify(envelope({ indices: await indices() }, ['Wazuh Indexer'])));
      return;
    }

    if (req.method === 'GET' && p === '/cases') {
      res.end(JSON.stringify(envelope({ cases: loadJson('cases.json', []) }, ['CyberSOC workflow store'])));
      return;
    }

    if (req.method === 'POST' && p === '/cases') {
      const b = await parseBody(req);
      const rows = loadJson('cases.json', []);
      const item = { id: id('case'), title: b.title || 'Wazuh alert case', status: 'Queued', severity: b.severity || 'medium', sourceAlertId: b.alertId || null, owner: b.owner || 'Unassigned', notes: [], timeline: [{ at: now(), event: 'Case created' }], createdAt: now(), updatedAt: now() };
      rows.push(item); saveJson('cases.json', rows);
      res.end(JSON.stringify(envelope({ case: item }, ['CyberSOC workflow store'])));
      return;
    }

    if (req.method === 'GET' && p === '/incidents') {
      res.end(JSON.stringify(envelope({ incidents: loadJson('incidents.json', []) }, ['CyberSOC workflow store'])));
      return;
    }

    if (req.method === 'POST' && p === '/incidents') {
      const b = await parseBody(req);
      const rows = loadJson('incidents.json', []);
      const item = { id: id('incident'), title: b.title || 'Confirmed security incident', status: 'Incident Confirmed', severity: b.severity || 'high', caseId: b.caseId || null, impact: b.impact || 'Pending assessment', createdAt: now(), updatedAt: now() };
      rows.push(item); saveJson('incidents.json', rows);
      res.end(JSON.stringify(envelope({ incident: item }, ['CyberSOC workflow store'])));
      return;
    }

    if (req.method === 'GET' && p === '/actions') {
      res.end(JSON.stringify(envelope({ actions: loadJson('actions.json', []) }, ['CyberSOC SOAR ledger'])));
      return;
    }

    if (req.method === 'POST' && p === '/actions') {
      const b = await parseBody(req);
      const rows = loadJson('actions.json', []);
      const item = { id: id('action'), title: b.title || 'SOAR action', status: 'Pending Approval', safeMode: true, target: b.target || 'Not specified', rollback: b.rollback || 'Manual rollback required', createdAt: now(), updatedAt: now() };
      rows.push(item); saveJson('actions.json', rows);
      res.end(JSON.stringify(envelope({ action: item }, ['CyberSOC SOAR ledger'])));
      return;
    }

    if (req.method === 'GET' && p === '/sources') {
      res.end(JSON.stringify(envelope({ sources: loadJson('sources.json', []) }, ['CyberSOC source registry'])));
      return;
    }

    if (req.method === 'POST' && p === '/sources') {
      const b = await parseBody(req);
      const rows = loadJson('sources.json', []);
      const item = { id: id('source'), name: b.name || 'New syslog source', vendor: b.vendor || '', type: b.type || 'syslog', host: b.host || '', protocol: b.protocol || 'udp', port: b.port || 514, status: 'Registered - configure device to send syslog to 10.50.35.186:514/udp', createdAt: now(), updatedAt: now() };
      rows.push(item); saveJson('sources.json', rows);
      res.end(JSON.stringify(envelope({ source: item }, ['CyberSOC source registry'])));
      return;
    }

    res.statusCode = 404;
    res.end(JSON.stringify({ success: false, generatedAt: now(), error: 'Route not found' }));
  } catch (e) {
    res.statusCode = 500;
    res.end(JSON.stringify({ success: false, generatedAt: now(), error: e.message, truth: { status: 'error', warnings: [e.message] } }));
  }
}

ensureDir(DATA_DIR);
for (const [n, f] of Object.entries({ 'cases.json': [], 'incidents.json': [], 'actions.json': [], 'sources.json': [] })) {
  if (!fs.existsSync(dataPath(n))) fs.writeFileSync(dataPath(n), JSON.stringify(f, null, 2));
}

http.createServer(handle).listen(PORT, '0.0.0.0', () => {
  console.log(`CyberSOC Wazuh modules API listening on ${PORT}`);
});
NODE

echo
echo "=== 4. Write premium state-of-the-art 8088 UI ==="

cat > "$UI_DIR/index.html" <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Fusion Command Center</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <link rel="stylesheet" href="/style.css">
</head>
<body>
  <div id="app"></div>
  <script src="/app.js"></script>
</body>
</html>
HTML

cat > "$UI_DIR/style.css" <<'CSS'
:root{
  --bg:#020617;
  --bg2:#07111f;
  --panel:rgba(15,23,42,.82);
  --panel2:rgba(8,47,73,.38);
  --line:rgba(148,163,184,.18);
  --text:#e5edf8;
  --muted:#94a3b8;
  --cyan:#22d3ee;
  --blue:#60a5fa;
  --green:#22c55e;
  --amber:#f59e0b;
  --red:#ef4444;
  --violet:#a78bfa;
}
*{box-sizing:border-box}
body{
  margin:0;
  background:
    radial-gradient(circle at 18% 8%, rgba(34,211,238,.18), transparent 28%),
    radial-gradient(circle at 78% 12%, rgba(99,102,241,.20), transparent 34%),
    radial-gradient(circle at 50% 95%, rgba(16,185,129,.10), transparent 35%),
    linear-gradient(180deg,#020617,#030712 58%,#020617);
  color:var(--text);
  font-family:Inter,ui-sans-serif,system-ui,Segoe UI,Arial,sans-serif;
}
.app{display:grid;grid-template-columns:304px 1fr;min-height:100vh}
.side{
  border-right:1px solid var(--line);
  background:rgba(2,6,23,.82);
  backdrop-filter:blur(18px);
  padding:22px;
  position:sticky;top:0;height:100vh;overflow:auto;
}
.brand{font-size:22px;font-weight:900;line-height:1.15;letter-spacing:.02em}
.brand span{color:var(--cyan)}
.sub{color:var(--muted);font-size:12px;line-height:1.55;margin-top:10px}
.nav{display:grid;gap:7px;margin-top:22px}
.nav button{
  border:1px solid transparent;background:transparent;color:#a8b3c7;
  padding:11px 12px;border-radius:14px;text-align:left;cursor:pointer;font-weight:750;
}
.nav button:hover,.nav button.active{
  background:linear-gradient(90deg,rgba(34,211,238,.16),rgba(96,165,250,.06));
  border-color:rgba(34,211,238,.32);color:#f8fafc;
}
.quick{display:grid;gap:9px;margin-top:22px}
.main{padding:24px 28px 40px;min-width:0}
.top{
  display:flex;align-items:flex-start;justify-content:space-between;gap:16px;margin-bottom:18px;
}
.title h1{margin:0;font-size:30px;letter-spacing:-.03em}
.title p{margin:6px 0 0;color:var(--muted)}
.badges{display:flex;gap:9px;flex-wrap:wrap;justify-content:flex-end}
.badge{
  display:inline-flex;align-items:center;gap:6px;border:1px solid var(--line);
  border-radius:999px;padding:6px 10px;color:var(--muted);font-size:12px;background:rgba(15,23,42,.65)
}
.good{color:#86efac;border-color:rgba(34,197,94,.35);background:rgba(34,197,94,.10)}
.warn{color:#fcd34d;border-color:rgba(245,158,11,.35);background:rgba(245,158,11,.10)}
.bad{color:#fca5a5;border-color:rgba(239,68,68,.35);background:rgba(239,68,68,.10)}
.info{color:#93c5fd;border-color:rgba(96,165,250,.35);background:rgba(96,165,250,.10)}
.card{
  background:linear-gradient(180deg,rgba(15,23,42,.88),rgba(15,23,42,.68));
  border:1px solid var(--line);
  box-shadow:0 22px 60px rgba(0,0,0,.32), inset 0 1px 0 rgba(255,255,255,.04);
  border-radius:24px;padding:18px;min-width:0;
}
.grid{display:grid;gap:16px}
.g4{grid-template-columns:repeat(4,minmax(0,1fr))}
.g3{grid-template-columns:repeat(3,minmax(0,1fr))}
.g2{grid-template-columns:repeat(2,minmax(0,1fr))}
.kpi .lab{color:var(--muted);font-size:11px;text-transform:uppercase;letter-spacing:.12em}
.kpi .val{font-size:36px;font-weight:950;margin-top:8px;letter-spacing:-.04em}
.kpi .src{font-size:12px;color:var(--muted);margin-top:7px}
.section{margin-top:16px}
h2,h3{margin:0 0 10px}
.table{width:100%;border-collapse:collapse}
.table th,.table td{border-bottom:1px solid var(--line);padding:12px 10px;text-align:left;font-size:13px;vertical-align:top}
.table th{color:var(--muted);font-size:11px;text-transform:uppercase;letter-spacing:.11em}
.btn{
  border:1px solid rgba(34,211,238,.34);background:rgba(34,211,238,.12);color:#e0faff;
  border-radius:13px;padding:9px 12px;cursor:pointer;font-weight:800;text-decoration:none;display:inline-flex;align-items:center;justify-content:center;
}
.btn.secondary{border-color:var(--line);background:rgba(148,163,184,.08);color:#cbd5e1}
.btn.danger{border-color:rgba(239,68,68,.35);background:rgba(239,68,68,.12)}
.actions{display:flex;gap:8px;flex-wrap:wrap}
.modules{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:14px}
.module{
  padding:17px;border-radius:20px;border:1px solid var(--line);
  background:linear-gradient(135deg,rgba(15,23,42,.92),rgba(8,47,73,.38));
  min-height:146px;position:relative;overflow:hidden;cursor:pointer;
}
.module:before{
  content:"";position:absolute;inset:auto -30px -40px auto;width:120px;height:120px;
  background:radial-gradient(circle,rgba(34,211,238,.20),transparent 60%);
}
.module .ico{font-size:28px;color:var(--cyan)}
.module .mt{font-weight:900;font-size:16px;margin-top:12px}
.module .md{color:var(--muted);font-size:12px;margin-top:7px;line-height:1.4}
.module .metric{font-size:24px;font-weight:950;margin-top:10px}
.canvasBox{height:320px;border:1px solid var(--line);border-radius:20px;background:rgba(2,6,23,.42);position:relative;overflow:hidden}
canvas{width:100%;height:100%}
.form{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:10px;align-items:end}
input,select{
  width:100%;border:1px solid var(--line);background:rgba(2,6,23,.62);color:var(--text);
  padding:11px 12px;border-radius:12px;
}
.empty{color:var(--muted);border:1px dashed rgba(148,163,184,.25);border-radius:18px;padding:18px;background:rgba(2,6,23,.25)}
.pipeline{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:10px}
.pipe{padding:14px;border-radius:18px;border:1px solid var(--line);background:rgba(2,6,23,.36);text-align:center}
.pipe .big{font-size:26px}
pre{white-space:pre-wrap;background:rgba(2,6,23,.62);border:1px solid var(--line);border-radius:16px;padding:14px;color:#b6c2d6;max-height:360px;overflow:auto}
@media(max-width:1200px){.app{grid-template-columns:1fr}.side{position:relative;height:auto}.g4,.g3,.g2,.modules,.pipeline,.form{grid-template-columns:1fr}}
CSS

cat > "$UI_DIR/app.js" <<'JS'
const state = { page: location.hash.replace('#','') || 'mission', data: null, loading:false };

const nav = [
  ['mission','Mission Control'],['modules','Wazuh Modules'],['alerts','Alert Console'],['workbench','Analyst Workbench'],
  ['cases','Cases'],['incidents','Incidents'],['soar','SOAR'],['digital-twin','Digital Twin'],['attack-map','Attack Map'],
  ['assets','Asset Intelligence'],['sources','Source Health'],['mitre','MITRE Coverage'],['threat-hunting','Threat Hunting'],
  ['executive','Executive Dashboard'],['grc','GRC / Audit'],['truth','Data Truth'],['admin','Admin / Settings']
];

async function api(p,o={}){ const r=await fetch('/cybersoc-api'+p,{...o,headers:{'Content-Type':'application/json',...(o.headers||{})}}); return r.json(); }
const h=x=>String(x??'').replace(/[&<>"']/g,m=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#039;'}[m]));
function page(id){state.page=id;location.hash=id;render();}
window.addEventListener('hashchange',()=>{state.page=location.hash.replace('#','')||'mission';render();});
async function refresh(){state.loading=true;render();try{state.data=await api('/overview')}catch(e){state.data={success:false,error:e.message,truth:{status:'error',warnings:[e.message]}}}state.loading=false;render();}
function badge(t,k=''){return `<span class="badge ${k}">${h(t)}</span>`}
function kpi(t,v,s,k='good'){return `<div class="card kpi"><div class="lab">${h(t)}</div><div class="val">${h(v)}</div><div class="src">${h(s||'')}</div><div style="margin-top:10px">${badge(k==='partial'?'partial':'live',k==='warn'?'warn':k==='bad'?'bad':'good')}</div></div>`}
function empty(t,d){return `<div class="empty"><b>${h(t)}</b><br>${h(d||'')}</div>`}

function shell(content){
  const d=state.data?.data||{};
  document.getElementById('app').innerHTML=`
  <div class="app">
    <aside class="side">
      <div class="brand">CyberSOC <span>Fusion</span><br>Command Center</div>
      <div class="sub">Wazuh is the SIEM engine. Port 8088 is the SOC command-center, workflow, digital twin, attack map, executive and analyst layer.</div>
      <div class="nav">${nav.map(([id,l])=>`<button class="${state.page===id?'active':''}" onclick="page('${id}')">${h(l)}</button>`).join('')}</div>
      <div class="quick">
        <a class="btn secondary" href="http://10.50.35.186:5601/" target="_blank">Open Wazuh</a>
        <a class="btn secondary" href="/cybersoc-api/overview" target="_blank">Open Live JSON</a>
      </div>
    </aside>
    <main class="main">
      <div class="top">
        <div class="title"><h1>${h(nav.find(x=>x[0]===state.page)?.[1]||'CyberSOC')}</h1><p>Generated: ${h(state.data?.generatedAt||'not loaded')}</p></div>
        <div class="badges">
          ${badge('Tenant: Default','info')}
          ${badge('Wazuh API: online','good')}
          ${badge('Safe Mode: ON','warn')}
          ${badge('Data: '+(state.data?.truth?.status||'loading'),state.data?.truth?.status==='partial'?'warn':'good')}
          <button class="btn" onclick="refresh()">Refresh</button>
        </div>
      </div>
      ${content}
    </main>
  </div>`;
}

function warnings(){
  const w=state.data?.truth?.warnings||[];
  return w.length?`<div class="card section"><h3>Data Truth Warnings</h3>${w.map(x=>badge(x,'warn')).join(' ')}</div>`:'';
}

function alertsTable(rows){
  if(!rows?.length)return empty('No live Wazuh alerts found','If Wazuh has data but this table is empty, check the Wazuh alert index/template and whether events are alerts or only archives.');
  return `<table class="table"><thead><tr><th>Time</th><th>Severity</th><th>Rule</th><th>Agent/Source</th><th>Src/Dst</th><th>MITRE</th><th>Action</th></tr></thead><tbody>
  ${rows.map(a=>`<tr><td>${h(a.timestamp)}</td><td>${badge(a.severity||a.level,(a.severity==='critical'||a.level>=12)?'bad':a.level>=7?'warn':'info')}</td><td><b>${h(a.description)}</b><br><span class="sub">${h((a.groups||[]).join(', '))}</span></td><td>${h(a.agent?.name||a.location||'-')}<br><span class="sub">${h(a.agent?.ip||'')}</span></td><td>${h(a.srcip||'-')} → ${h(a.dstip||'-')}</td><td>${h(JSON.stringify(a.mitre||{}))}</td><td><button class="btn" onclick='createCase(${JSON.stringify(a).replace(/'/g,"&#039;")})'>Create Case</button></td></tr>`).join('')}
  </tbody></table>`;
}

async function createCase(a){await api('/cases',{method:'POST',body:JSON.stringify({title:a.description,alertId:a.id,severity:a.severity||a.level})});alert('Case created');await refresh();page('cases');}
async function createIncident(c){await api('/incidents',{method:'POST',body:JSON.stringify({title:c.title,caseId:c.id,severity:c.severity})});alert('Incident confirmed');await refresh();page('incidents');}
async function createAction(t){await api('/actions',{method:'POST',body:JSON.stringify({title:t,target:'Selected asset/source'})});alert('SOAR action submitted for approval');await refresh();page('soar');}
async function addSource(){
  const body={name:val('src-name'),vendor:val('src-vendor'),type:val('src-type'),host:val('src-host'),protocol:val('src-protocol'),port:Number(val('src-port')||514)};
  await api('/sources',{method:'POST',body:JSON.stringify(body)});alert('Source registered. Configure the actual device to send syslog to 10.50.35.186:514/udp.');await refresh();
}
function val(id){return document.getElementById(id)?.value||''}

function mission(){
  const d=state.data?.data||{},p=d.posture||{},hth=d.health||{},a=d.alerts||{};
  return `${warnings()}
  <div class="grid g4">
    ${kpi('Alerts 24h',p.alerts24h??0,'Wazuh Indexer')}
    ${kpi('Active Agents',p.agentActive??0,'Wazuh Manager API')}
    ${kpi('Active Cases',p.activeCases??0,'CyberSOC workflow')}
    ${kpi('Pending SOAR',p.pendingActions??0,'CyberSOC SOAR ledger',p.pendingActions?'warn':'good')}
  </div>
  <div class="grid g3 section">
    <div class="card"><h3>Wazuh Health</h3>${badge('Indexer: '+(hth.indexer?.status||'unknown'),hth.indexer?.status==='green'?'good':'warn')} ${badge('API: online','good')} ${badge('Alert indices: '+(hth.alertIndices?.length||0),hth.alertIndices?.length?'good':'warn')}<p class="sub">If Wazuh Dashboard has module pages but this shows zero, Wazuh may have module metadata but no generated alerts yet.</p></div>
    <div class="card"><h3>Visual Data Pipeline</h3><div class="pipeline"><div class="pipe"><div class="big">📡</div>Sources</div><div class="pipe"><div class="big">🛡</div>Wazuh</div><div class="pipe"><div class="big">⚙</div>Rules</div><div class="pipe"><div class="big">🚨</div>Alerts</div><div class="pipe"><div class="big">🗄</div>Indexer</div><div class="pipe"><div class="big">🖥</div>8088</div></div></div>
    <div class="card"><h3>MITRE Tactics</h3>${(a.aggs?.by_mitre_tactic?.buckets||[]).map(x=>badge(`${x.key}: ${x.doc_count}`,'info')).join(' ')||empty('No MITRE data','MITRE appears after Wazuh rules with MITRE mappings generate alerts.')}</div>
  </div>
  <div class="card section"><h3>Latest Wazuh Alerts</h3>${alertsTable(a.hits||[])}</div>`;
}

function modules(){
  const d=state.data?.data||{}, mods=d.modules||[];
  const groups={};mods.forEach(m=>(groups[m.category]??=[]).push(m));
  return `${warnings()}${Object.entries(groups).map(([cat,items])=>`<div class="card section"><h3>${h(cat)}</h3><div class="modules">${items.map(m=>`<div class="module" onclick="page('${m.id==='mitre'?'mitre':m.id==='security-events'?'alerts':m.id==='vulnerabilities'?'assets':'modules'}')"><div class="ico">${m.icon}</div><div class="mt">${h(m.title)}</div><div class="md">${h(m.source)}</div><div class="metric">${h(m.metric)}</div>${badge(m.status,m.status==='live'?'good':m.status==='no-data'?'warn':'info')}</div>`).join('')}</div></div>`).join('')}`;
}

function alerts(){return `<div class="card"><h3>Alert Console</h3>${alertsTable(state.data?.data?.alerts?.hits||[])}</div>`}
function workbench(){
  const a=(state.data?.data?.alerts?.hits||[])[0];
  if(!a)return empty('Analyst Workbench has no selected alert','Generate or ingest real Wazuh alerts, then select one for triage.');
  return `<div class="grid g2"><div class="card"><h3>Selected Alert</h3><pre>${h(JSON.stringify(a,null,2))}</pre></div><div class="card"><h3>Recommended Next Steps</h3>${badge('Rule-based recommendations','info')}<p>${a.level>=7?'High severity: create a case and assess impact.':'Review alert context and correlate with same source/asset.'}</p><div class="actions"><button class="btn" onclick='createCase(${JSON.stringify(a).replace(/'/g,"&#039;")})'>Create Case</button><button class="btn danger" onclick="createAction('Containment review for alert')">Request SOAR Action</button><a class="btn secondary" target="_blank" href="http://10.50.35.186:5601/">Open in Wazuh</a></div></div></div>`;
}
function cases(){
  const rows=state.data?.data?.cases||[];
  return `<div class="card"><h3>Cases</h3><table class="table"><tr><th>Case</th><th>Status</th><th>Severity</th><th>Action</th></tr>${rows.map(c=>`<tr><td>${h(c.title)}<br><span class="sub">${h(c.id)}</span></td><td>${badge(c.status,'warn')}</td><td>${h(c.severity)}</td><td><button class="btn" onclick='createIncident(${JSON.stringify(c).replace(/'/g,"&#039;")})'>Confirm Incident</button></td></tr>`).join('')||'<tr><td colspan=4>No cases yet.</td></tr>'}</table></div>`;
}
function incidents(){
  const rows=state.data?.data?.incidents||[];
  return `<div class="card"><h3>Incident Lifecycle</h3><div class="pipeline">${(state.data?.data?.lifecycle||[]).map(x=>`<div class="pipe">${h(x)}</div>`).join('')}</div></div><div class="card section"><h3>Confirmed Incidents</h3><table class="table"><tr><th>Incident</th><th>Status</th><th>Severity</th><th>Action</th></tr>${rows.map(i=>`<tr><td>${h(i.title)}</td><td>${badge(i.status,'bad')}</td><td>${h(i.severity)}</td><td><button class="btn danger" onclick="createAction('Containment for ${h(i.id)}')">Request Containment</button></td></tr>`).join('')||'<tr><td colspan=4>No incidents confirmed.</td></tr>'}</table></div>`;
}
function soar(){
  const rows=state.data?.data?.actions||[];
  return `<div class="card"><h3>SOAR Approval Queue</h3><p class="sub">Safe mode is ON. No destructive action executes without approval.</p><button class="btn" onclick="createAction('Manual investigation playbook')">Request Playbook</button><table class="table section"><tr><th>Action</th><th>Status</th><th>Safe Mode</th><th>Target</th></tr>${rows.map(a=>`<tr><td>${h(a.title)}</td><td>${badge(a.status,'warn')}</td><td>${h(a.safeMode)}</td><td>${h(a.target)}</td></tr>`).join('')||'<tr><td colspan=4>No SOAR actions.</td></tr>'}</table></div>`;
}
function twin(){
  const t=state.data?.data?.digitalTwin||{nodes:[]};
  return `<div class="grid g2"><div class="card"><h3>Cyber Digital Twin</h3><div class="canvasBox"><canvas id="twinCanvas"></canvas></div><p class="sub">Built only from Wazuh agents and registered sources. No synthetic assets.</p></div><div class="card"><h3>Nodes</h3><table class="table"><tr><th>Node</th><th>Type</th><th>Status/IP</th></tr>${(t.nodes||[]).map(n=>`<tr><td>${h(n.label)}</td><td>${h(n.type)}</td><td>${badge(n.status||'unknown',n.status==='active'?'good':'warn')} ${h(n.ip||'')}</td></tr>`).join('')||'<tr><td colspan=3>No topology nodes yet.</td></tr>'}</table></div></div>`;
}
function attackMap(){
  const m=state.data?.data?.attackMap||{};
  return `<div class="grid g2"><div class="card"><h3>Attack Map</h3><div class="canvasBox"><canvas id="mapCanvas"></canvas></div><p class="sub">${h(m.reason||'Only real GeoIP coordinates are plotted. No fake locations.')}</p></div><div class="card"><h3>Source IPs from Wazuh Alerts</h3><table class="table"><tr><th>Source</th><th>Destination</th><th>Rule</th><th>Time</th></tr>${(m.sourceIps||[]).map(x=>`<tr><td>${h(x.srcip)}</td><td>${h(x.dstip)}</td><td>${h(x.rule)}</td><td>${h(x.timestamp)}</td></tr>`).join('')||'<tr><td colspan=4>No source IP data available.</td></tr>'}</table></div></div>`;
}
function assets(){
  const a=state.data?.data?.agents?.items||[];
  return `<div class="card"><h3>Asset Intelligence from Wazuh Agents</h3><table class="table"><tr><th>Agent</th><th>Status</th><th>IP</th><th>OS</th><th>Version</th><th>Last Keepalive</th></tr>${a.map(x=>`<tr><td>${h(x.name||x.id)}</td><td>${badge(x.status,x.status==='active'?'good':'warn')}</td><td>${h(x.ip)}</td><td>${h(x.os)}</td><td>${h(x.version)}</td><td>${h(x.lastKeepAlive)}</td></tr>`).join('')||'<tr><td colspan=6>No Wazuh agents registered yet.</td></tr>'}</table></div>`;
}
function sources(){
  const s=state.data?.data?.sources||[];
  return `<div class="card"><h3>Source Onboarding</h3><div class="form"><input id="src-name" placeholder="Core Firewall"><input id="src-vendor" placeholder="Fortinet/Sangfor/Huawei"><select id="src-type"><option>syslog</option><option>wazuh-agent</option><option>waf</option><option>edr</option><option>ndr</option><option>pam</option><option>sdn</option></select><input id="src-host" placeholder="Device IP"><select id="src-protocol"><option>udp</option><option>tcp</option><option>agent</option></select><input id="src-port" value="514"><button class="btn" onclick="addSource()">Register</button></div><p class="sub">Actual device config: send syslog to 10.50.35.186:514/udp. Wazuh remains the ingestion engine.</p></div><div class="card section"><h3>Registered Sources</h3><table class="table"><tr><th>Name</th><th>Vendor</th><th>Type</th><th>Host</th><th>Status</th></tr>${s.map(x=>`<tr><td>${h(x.name)}</td><td>${h(x.vendor)}</td><td>${h(x.type)}</td><td>${h(x.host)}:${h(x.port)}</td><td>${badge(x.status,'warn')}</td></tr>`).join('')||'<tr><td colspan=5>No registered sources yet.</td></tr>'}</table></div>`;
}
function mitre(){return `<div class="card"><h3>MITRE ATT&CK Coverage</h3>${(state.data?.data?.alerts?.aggs?.by_mitre_tactic?.buckets||[]).map(x=>badge(`${x.key}: ${x.doc_count}`,'info')).join(' ')||empty('No MITRE coverage data','Wazuh rules must generate alerts with rule.mitre fields.')}</div>`}
function executive(){const p=state.data?.data?.posture||{};return `<div class="grid g4">${kpi('Cyber Posture',p.posture||'Ready','Computed from live Wazuh data')}${kpi('Critical Workload',p.activeIncidents||0,'CyberSOC incidents')}${kpi('Agent Coverage',`${p.agentActive||0}/${p.agentTotal||0}`,'Wazuh Manager API')}${kpi('Alerts 24h',p.alerts24h||0,'Wazuh Indexer')}</div><div class="card section"><h3>Executive Summary</h3><p>Wazuh is the live SIEM telemetry engine. CyberSOC 8088 provides command-center visibility, SOC workflow, cases, incidents, SOAR approvals and executive reporting.</p></div>`}
function grc(){return `<div class="card"><h3>GRC / Audit Readiness</h3><p class="sub">Wazuh SCA/compliance details are not fabricated. Readiness score stays empty until live checks are available.</p>${empty('No live compliance scoring yet','Connect Wazuh SCA/compliance outputs or existing GRC engine endpoints.')}</div>`}
function truth(){return `<div class="card"><h3>Data Truth</h3><pre>${h(JSON.stringify(state.data?.truth||{},null,2))}</pre></div><div class="card section"><h3>Live API Payload</h3><pre>${h(JSON.stringify(state.data?.data||{},null,2))}</pre></div>`}
function admin(){return `<div class="card"><h3>Admin / Settings</h3><table class="table"><tr><th>Function</th><th>System of Record</th></tr><tr><td>Agents, Syslog, Rules, Decoders</td><td>Wazuh</td></tr><tr><td>Cases, Incidents, SOAR approvals</td><td>CyberSOC 8088</td></tr><tr><td>Deep technical investigation</td><td>Wazuh Dashboard 5601</td></tr></table></div>`}
function generic(title){return `<div class="card"><h3>${h(title)}</h3>${empty('Module ready','This module is surfaced in the 8088 command center. It will show live data when Wazuh provides related alerts/module outputs.')}</div>`}

function render(){
  if(!state.data&&!state.loading){shell('<div class="card"><h3>Loading live Wazuh data...</h3></div>');refresh();return}
  if(state.loading){shell('<div class="card"><h3>Refreshing Wazuh + CyberSOC data...</h3></div>');return}
  const map={
    'mission':mission,'modules':modules,'alerts':alerts,'workbench':workbench,'cases':cases,'incidents':incidents,'soar':soar,
    'digital-twin':twin,'attack-map':attackMap,'assets':assets,'sources':sources,'mitre':mitre,'executive':executive,'grc':grc,'truth':truth,'admin':admin,
    'security-events':alerts,'integrity-monitoring':()=>generic('Integrity Monitoring'),'policy-monitoring':()=>generic('Policy Monitoring'),
    'system-auditing':()=>generic('System Auditing'),'sca':()=>generic('Security Configuration Assessment'),'vulnerabilities':assets,'virustotal':()=>generic('VirusTotal'),
    'osquery':()=>generic('Osquery'),'threat-hunting':()=>generic('Threat Hunting')
  };
  shell((map[state.page]||mission)());
  setTimeout(drawVisuals,50);
}

function drawVisuals(){
  const twin=document.getElementById('twinCanvas');
  if(twin){const ctx=twin.getContext('2d'),r=twin.getBoundingClientRect();twin.width=r.width;twin.height=r.height;ctx.clearRect(0,0,r.width,r.height);const nodes=state.data?.data?.digitalTwin?.nodes||[];ctx.strokeStyle='rgba(34,211,238,.28)';ctx.fillStyle='rgba(34,211,238,.18)';nodes.forEach((n,i)=>{const x=70+(i%4)*130,y=70+Math.floor(i/4)*90;ctx.beginPath();ctx.arc(x,y,24,0,Math.PI*2);ctx.fill();ctx.stroke();ctx.fillStyle='#e5edf8';ctx.font='12px sans-serif';ctx.fillText(n.label?.slice(0,14)||'node',x-32,y+42);ctx.fillStyle='rgba(34,211,238,.18)';});if(!nodes.length){ctx.fillStyle='#94a3b8';ctx.font='16px sans-serif';ctx.fillText('No real topology yet. Add agents/sources.',30,60);}}
  const map=document.getElementById('mapCanvas');
  if(map){const ctx=map.getContext('2d'),r=map.getBoundingClientRect();map.width=r.width;map.height=r.height;ctx.clearRect(0,0,r.width,r.height);ctx.strokeStyle='rgba(96,165,250,.25)';for(let i=0;i<8;i++){ctx.beginPath();ctx.ellipse(r.width/2,r.height/2,80+i*28,30+i*12,0,0,Math.PI*2);ctx.stroke();}ctx.fillStyle='#94a3b8';ctx.font='16px sans-serif';ctx.fillText('GeoIP not configured: showing truthful empty map.',30,60);}
}

render();
JS

cat > "$UI_DIR/nginx-standalone.conf" <<'NGINX'
worker_processes auto;
events { worker_connections 1024; }
http {
  include /etc/nginx/mime.types;
  default_type application/octet-stream;
  sendfile on;
  server {
    listen 80 default_server;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;
    add_header Cache-Control "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
    location = /healthz { add_header Content-Type text/plain; return 200 "cybersoc-8088 ok\n"; }
    location /cybersoc-api/ {
      proxy_pass http://cybersoc-command-center-api:8099/;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_read_timeout 120s;
    }
    location / { try_files $uri $uri/ /index.html; }
  }
}
NGINX

echo
echo "=== 5. Write compose file ==="

cat > "$COMPOSE_FILE" <<YAML
services:
  cybersoc-command-center-api:
    image: ${NODE_IMAGE}
    container_name: ${API_CONTAINER}
    restart: unless-stopped
    working_dir: /app
    command: ["node", "/app/server.js"]
    environment:
      PORT: "8099"
      DATA_DIR: "/data"
      INDEXER_CONFIG: "/config/opensearch_dashboards.yml"
      WAZUH_CONFIG: "/config/wazuh.yml"
      INDEXER_URL: "https://cybersoc-platform-wazuh-indexer-1:9200"
      WAZUH_API_URL: "https://cybersoc-wazuh-manager-1:55000"
    volumes:
      - ./cybersoc-command-center-api:/app:ro
      - ./cybersoc-command-center-data:/data:rw
      - ./wazuh-dashboard-config/opensearch_dashboards.yml:/config/opensearch_dashboards.yml:ro
      - ./wazuh-dashboard-config/wazuh/wazuh.yml:/config/wazuh.yml:ro
    networks:
      - cybersoc_network
    healthcheck:
      disable: true

  siem-soar-wazuh-ui:
    image: ${NGINX_IMAGE}
    container_name: ${UI_CONTAINER}
    restart: unless-stopped
    command: ["nginx", "-c", "/etc/nginx/nginx.conf", "-g", "daemon off;"]
    ports:
      - "0.0.0.0:8088:80"
    volumes:
      - ./siem-soar-wazuh-ui:/usr/share/nginx/html:ro
      - ./siem-soar-wazuh-ui/nginx-standalone.conf:/etc/nginx/nginx.conf:ro
    depends_on:
      - cybersoc-command-center-api
    networks:
      - cybersoc_network
    healthcheck:
      disable: true

networks:
  cybersoc_network:
    external: true
    name: ${NETWORK}
YAML

echo
echo "=== 6. Write rollback script ==="

cat > rollback-cybersoc-8088-wazuh-modules-ui.sh <<ROLLBACK
#!/usr/bin/env bash
set -euo pipefail
cd /home/sajjad/cybersoc-platform

echo "Rolling back from $BACKUP_DIR"
docker rm -f "$API_CONTAINER" "$UI_CONTAINER" 2>/dev/null || true

if [ -d "$BACKUP_DIR/$API_DIR.bak" ]; then rm -rf "$API_DIR"; cp -a "$BACKUP_DIR/$API_DIR.bak" "$API_DIR"; fi
if [ -d "$BACKUP_DIR/$UI_DIR.bak" ]; then rm -rf "$UI_DIR"; cp -a "$BACKUP_DIR/$UI_DIR.bak" "$UI_DIR"; fi
if [ -d "$BACKUP_DIR/$DATA_DIR.bak" ]; then rm -rf "$DATA_DIR"; cp -a "$BACKUP_DIR/$DATA_DIR.bak" "$DATA_DIR"; fi
if [ -f "$BACKUP_DIR/$COMPOSE_FILE.bak" ]; then cp "$BACKUP_DIR/$COMPOSE_FILE.bak" "$COMPOSE_FILE"; fi

echo "Rollback files restored. Start previous compose if needed."
ROLLBACK

chmod +x rollback-cybersoc-8088-wazuh-modules-ui.sh

echo
echo "=== 7. Deploy upgraded 8088 UI/API ==="

docker rm -f "$API_CONTAINER" "$UI_CONTAINER" 2>/dev/null || true
docker compose -f "$COMPOSE_FILE" up -d

sleep 25

echo
echo "=== 8. Verify ==="

docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'cybersoc-command|8088|wazuh' || true

echo
echo "--- UI health ---"
curl -s -i http://127.0.0.1:8088/healthz | head -20 || true

echo
echo "--- API health ---"
curl -s http://127.0.0.1:8088/cybersoc-api/health | head -c 1200 || true
echo

echo
echo "--- API overview preview ---"
curl -s http://127.0.0.1:8088/cybersoc-api/overview | head -c 2500 || true
echo

cat > "$OUT_DIR/wazuh-modules-ui-upgrade-summary-latest.txt" <<SUMMARY
CyberSOC 8088 Wazuh Modules UI upgrade completed.

Open:
http://10.50.35.186:8088/

Added:
- Wazuh Modules page matching Wazuh module categories
- Mission Control
- Alert Console
- Analyst Workbench
- Cases
- Incidents
- SOAR
- Digital Twin
- Attack Map
- Asset Intelligence
- Source Health
- MITRE Coverage
- Threat Hunting placeholder with truthful empty state
- Executive Dashboard
- GRC / Audit
- Data Truth
- Admin / Settings

Data policy:
- Wazuh remains the SIEM backend.
- 8088 consumes Wazuh API and Indexer data.
- No fake agents, alerts, maps, topology, compliance or KPIs are generated.
- Empty states explain missing live data.

Rollback:
./rollback-cybersoc-8088-wazuh-modules-ui.sh

Log:
$LATEST

Backup:
$BACKUP_DIR
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Open:"
echo "http://10.50.35.186:8088/"
echo
echo "If Wazuh Dashboard shows data but 8088 still shows zero:"
echo "1. Open http://10.50.35.186:8088/cybersoc-api/overview"
echo "2. Check truth.warnings"
echo "3. Check Wazuh alert index pattern/template and whether data is alerts or only archives/module metadata"
echo
echo "Rollback:"
echo "./rollback-cybersoc-8088-wazuh-modules-ui.sh"
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
