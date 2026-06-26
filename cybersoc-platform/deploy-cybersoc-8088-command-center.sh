#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/cybersoc-command-center"
BACKUP_DIR="backups/cybersoc-command-center-$TS"

API_DIR="cybersoc-command-center-api"
DATA_DIR="cybersoc-command-center-data"
UI_DIR="siem-soar-wazuh-ui"
COMPOSE_FILE="docker-compose.cybersoc-command-center.yml"

API_CONTAINER="cybersoc-command-center-api"
UI_CONTAINER="cybersoc-siem-soar-wazuh-ui"

OPENSEARCH_CFG="wazuh-dashboard-config/opensearch_dashboards.yml"
WAZUH_CFG="wazuh-dashboard-config/wazuh/wazuh.yml"

mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$API_DIR" "$DATA_DIR" "$UI_DIR"

LOG="$OUT_DIR/deploy-cybersoc-command-center-$TS.log"
LATEST="$OUT_DIR/deploy-cybersoc-command-center-latest.log"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Deploy CyberSOC 8088 Command Center on Wazuh backend"
echo "============================================================"

echo
echo "=== 1. Validate required Wazuh config files ==="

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

echo "Wazuh config files found."

echo
echo "=== 2. Detect Docker network ==="

NETWORK="${CYBERSOC_NETWORK:-}"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-wazuh-manager-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-platform-wazuh-indexer-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-platform-backend-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect CyberSOC Docker network."
  docker network ls
  exit 1
fi

echo "Using network: $NETWORK"

echo
echo "=== 3. Detect local Node-capable image ==="

NODE_IMAGE=""

for candidate in \
  "$(docker inspect cybersoc-platform-backend-1 --format '{{.Config.Image}}' 2>/dev/null || true)" \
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
  echo "ERROR: No local Node-capable Docker image found."
  echo "Because this server is offline, load a Node image or use an existing backend image with Node."
  exit 1
fi

echo "Using Node image: $NODE_IMAGE"

echo
echo "=== 4. Detect local Nginx-capable image ==="

NGINX_IMAGE=""

for candidate in \
  "$(docker inspect "$UI_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true)" \
  "$(docker inspect cybersoc-platform-frontend-1 --format '{{.Config.Image}}' 2>/dev/null || true)" \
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
  echo "ERROR: No local Nginx-capable image found."
  exit 1
fi

echo "Using Nginx image: $NGINX_IMAGE"

echo
echo "=== 5. Backup current 8088 UI/API files ==="

[ -d "$API_DIR" ] && cp -a "$API_DIR" "$BACKUP_DIR/$API_DIR.bak" || true
[ -d "$UI_DIR" ] && cp -a "$UI_DIR" "$BACKUP_DIR/$UI_DIR.bak" || true
[ -f "$COMPOSE_FILE" ] && cp "$COMPOSE_FILE" "$BACKUP_DIR/$COMPOSE_FILE.bak" || true

echo
echo "=== 6. Write server-side CyberSOC API bridge ==="

cat > "$API_DIR/server.js" <<'NODE'
const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const PORT = Number(process.env.PORT || 8099);

const INDEXER_CONFIG = process.env.INDEXER_CONFIG || '/config/opensearch_dashboards.yml';
const WAZUH_CONFIG = process.env.WAZUH_CONFIG || '/config/wazuh.yml';

const DATA_DIR = process.env.DATA_DIR || '/data';

const INDEXER_URL_OVERRIDE = process.env.INDEXER_URL || '';
const WAZUH_API_URL_OVERRIDE = process.env.WAZUH_API_URL || 'https://cybersoc-wazuh-manager-1:55000';

const insecureAgent = new https.Agent({ rejectUnauthorized: false });

function now() {
  return new Date().toISOString();
}

function readFileSafe(file) {
  try { return fs.readFileSync(file, 'utf8'); } catch { return ''; }
}

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function dataFile(name) {
  ensureDir(DATA_DIR);
  return path.join(DATA_DIR, name);
}

function loadJson(name, fallback) {
  const f = dataFile(name);
  try {
    if (!fs.existsSync(f)) {
      fs.writeFileSync(f, JSON.stringify(fallback, null, 2));
      return fallback;
    }
    return JSON.parse(fs.readFileSync(f, 'utf8'));
  } catch {
    return fallback;
  }
}

function saveJson(name, data) {
  const f = dataFile(name);
  fs.writeFileSync(f, JSON.stringify(data, null, 2));
}

function extractYamlScalar(text, key) {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const re = new RegExp(`^\\s*${escaped}\\s*:\\s*["']?([^"'\n]+)["']?\\s*$`, 'm');
  const m = text.match(re);
  return m ? m[1].trim() : '';
}

function parseIndexerConfig() {
  const text = readFileSafe(INDEXER_CONFIG);

  let host = INDEXER_URL_OVERRIDE;
  if (!host) {
    const m = text.match(/opensearch\.hosts\s*:\s*\[\s*["']([^"']+)["']/);
    host = m ? m[1] : 'https://cybersoc-platform-wazuh-indexer-1:9200';
  }

  host = host.replace('https://127.0.0.1:9200', 'https://cybersoc-platform-wazuh-indexer-1:9200')
             .replace('https://localhost:9200', 'https://cybersoc-platform-wazuh-indexer-1:9200');

  return {
    host,
    username: process.env.INDEXER_USERNAME || extractYamlScalar(text, 'opensearch.username'),
    password: process.env.INDEXER_PASSWORD || extractYamlScalar(text, 'opensearch.password')
  };
}

function parseWazuhConfig() {
  const text = readFileSafe(WAZUH_CONFIG);

  const url = WAZUH_API_URL_OVERRIDE || `${extractYamlScalar(text, 'url')}:${extractYamlScalar(text, 'port') || '55000'}`;

  return {
    baseUrl: url,
    username: process.env.WAZUH_API_USERNAME || extractYamlScalar(text, 'username'),
    password: process.env.WAZUH_API_PASSWORD || extractYamlScalar(text, 'password')
  };
}

function basicAuth(user, pass) {
  return `Basic ${Buffer.from(`${user}:${pass}`).toString('base64')}`;
}

function requestJson(url, options = {}) {
  return new Promise((resolve) => {
    const target = new URL(url);
    const lib = target.protocol === 'https:' ? https : http;

    const headers = Object.assign({ Accept: 'application/json' }, options.headers || {});
    let body = options.body;

    if (body && typeof body !== 'string') {
      body = JSON.stringify(body);
      headers['Content-Type'] = 'application/json';
      headers['Content-Length'] = Buffer.byteLength(body);
    }

    const req = lib.request({
      method: options.method || 'GET',
      hostname: target.hostname,
      port: target.port,
      path: `${target.pathname}${target.search}`,
      headers,
      agent: target.protocol === 'https:' ? insecureAgent : undefined,
      timeout: options.timeout || 12000
    }, (res) => {
      let raw = '';
      res.on('data', chunk => { raw += chunk.toString(); });
      res.on('end', () => {
        let json = null;
        try { json = raw ? JSON.parse(raw) : null; } catch {}
        resolve({
          ok: res.statusCode >= 200 && res.statusCode < 300,
          status: res.statusCode,
          json,
          body: raw
        });
      });
    });

    req.on('timeout', () => req.destroy(new Error('timeout')));
    req.on('error', err => resolve({ ok: false, status: 0, error: err.message, json: null, body: '' }));

    if (body) req.write(body);
    req.end();
  });
}

async function indexer(pathname, method = 'GET', body = null) {
  const cfg = parseIndexerConfig();
  return requestJson(`${cfg.host}${pathname}`, {
    method,
    body,
    headers: {
      Authorization: basicAuth(cfg.username, cfg.password)
    }
  });
}

let cachedToken = null;
let cachedTokenUntil = 0;

async function getWazuhToken() {
  const cfg = parseWazuhConfig();

  if (cachedToken && Date.now() < cachedTokenUntil) {
    return { ok: true, token: cachedToken, status: 200 };
  }

  const r = await requestJson(`${cfg.baseUrl}/security/user/authenticate`, {
    headers: {
      Authorization: basicAuth(cfg.username, cfg.password)
    }
  });

  const token = r.json?.data?.token || r.json?.token || null;

  if (r.ok && token) {
    cachedToken = token;
    cachedTokenUntil = Date.now() + 5 * 60 * 1000;
    return { ok: true, token, status: r.status };
  }

  return { ok: false, status: r.status, error: r.error || r.body || 'Authentication failed' };
}

async function wazuh(pathname) {
  const cfg = parseWazuhConfig();
  const auth = await getWazuhToken();

  if (!auth.ok) {
    return {
      ok: false,
      status: auth.status,
      error: auth.error || 'Wazuh API authentication failed',
      json: null
    };
  }

  return requestJson(`${cfg.baseUrl}${pathname}`, {
    headers: {
      Authorization: `Bearer ${auth.token}`
    }
  });
}

function envelope(data, meta = {}) {
  return {
    success: true,
    generatedAt: now(),
    truth: {
      status: meta.status || 'live',
      source: meta.source || [],
      warnings: meta.warnings || []
    },
    data
  };
}

function publicHealth() {
  const idx = parseIndexerConfig();
  const wz = parseWazuhConfig();

  return {
    service: 'cybersoc-command-center-api',
    version: '1.0.0',
    generatedAt: now(),
    sources: {
      wazuhIndexer: idx.host,
      wazuhManagerApi: wz.baseUrl
    },
    credentialsLoaded: Boolean(idx.username && idx.password && wz.username && wz.password),
    secretsExposed: false
  };
}

function latestAlertsFromSearch(search) {
  const hits = search?.json?.hits?.hits || [];
  return hits.map(hit => {
    const s = hit._source || {};
    return {
      id: hit._id,
      timestamp: s.timestamp || s['@timestamp'] || null,
      level: s.rule?.level ?? null,
      ruleId: s.rule?.id || null,
      description: s.rule?.description || null,
      groups: s.rule?.groups || [],
      mitre: s.rule?.mitre || null,
      agent: {
        id: s.agent?.id || null,
        name: s.agent?.name || null,
        ip: s.agent?.ip || null
      },
      location: s.location || null,
      decoder: s.decoder?.name || null,
      source: 'Wazuh Indexer'
    };
  });
}

async function buildOverview() {
  const warnings = [];

  const cluster = await indexer('/_cluster/health');
  if (!cluster.ok) warnings.push(`Indexer cluster health failed HTTP ${cluster.status}: ${cluster.error || ''}`);

  const indices = await indexer('/_cat/indices/wazuh-alerts-*?format=json&s=index');
  if (!indices.ok) warnings.push(`wazuh-alerts-* index check failed HTTP ${indices.status}`);

  const searchBody = {
    size: 25,
    sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }],
    query: {
      range: {
        timestamp: {
          gte: 'now-24h'
        }
      }
    },
    aggs: {
      by_level: { terms: { field: 'rule.level', size: 20 } },
      by_agent: { terms: { field: 'agent.name', size: 10 } },
      by_rule_group: { terms: { field: 'rule.groups', size: 10 } },
      by_mitre_tactic: { terms: { field: 'rule.mitre.tactic', size: 10 } }
    }
  };

  let alertSearch = await indexer('/wazuh-alerts-*/_search', 'POST', searchBody);

  if (!alertSearch.ok) {
    warnings.push(`24h alert search using timestamp failed HTTP ${alertSearch.status}; retrying without range`);
    alertSearch = await indexer('/wazuh-alerts-*/_search', 'POST', {
      size: 25,
      sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }],
      query: { match_all: {} },
      aggs: searchBody.aggs
    });
  }

  if (!alertSearch.ok) warnings.push(`Alert search failed HTTP ${alertSearch.status}: ${alertSearch.error || ''}`);

  const agents = await wazuh('/agents?limit=20&sort=name');
  if (!agents.ok) warnings.push(`Wazuh agents API failed HTTP ${agents.status}: ${agents.error || ''}`);

  const agentSummary = await wazuh('/agents/summary/status');
  if (!agentSummary.ok) warnings.push(`Wazuh agent status summary failed HTTP ${agentSummary.status}: ${agentSummary.error || ''}`);

  const cases = loadJson('cases.json', []);
  const incidents = loadJson('incidents.json', []);
  const actions = loadJson('actions.json', []);
  const sources = loadJson('sources.json', []);

  const aggs = alertSearch.json?.aggregations || {};
  const latestAlerts = latestAlertsFromSearch(alertSearch);
  const totalAlerts = alertSearch.json?.hits?.total?.value ?? alertSearch.json?.hits?.total ?? latestAlerts.length;

  const agentItems = agents.json?.data?.affected_items || [];

  const activeCases = cases.filter(c => !['Closed', 'Resolved'].includes(c.status));
  const activeIncidents = incidents.filter(i => !['Closed', 'Resolved'].includes(i.status));

  return envelope({
    posture: {
      liveMode: true,
      safeMode: true,
      currentPosture: totalAlerts > 0 ? 'Attention Required' : 'No live alerts detected',
      alerts24h: totalAlerts,
      activeCases: activeCases.length,
      activeIncidents: activeIncidents.length,
      pendingActions: actions.filter(a => a.status === 'Pending Approval').length
    },
    health: {
      indexer: {
        status: cluster.json?.status || 'unknown',
        nodes: cluster.json?.number_of_nodes ?? null,
        source: 'Wazuh Indexer /_cluster/health',
        httpStatus: cluster.status
      },
      managerApi: {
        status: agents.ok || agentSummary.ok ? 'online' : 'partial/error',
        source: 'Wazuh Manager API',
        agentsHttpStatus: agents.status,
        summaryHttpStatus: agentSummary.status
      },
      indices: {
        pattern: 'wazuh-alerts-*',
        count: Array.isArray(indices.json) ? indices.json.length : 0,
        names: Array.isArray(indices.json) ? indices.json.slice(0, 8).map(i => i.index) : [],
        source: 'Wazuh Indexer _cat/indices'
      }
    },
    alerts: {
      total: totalAlerts,
      latest: latestAlerts,
      byLevel: aggs.by_level?.buckets || [],
      byAgent: aggs.by_agent?.buckets || [],
      byRuleGroup: aggs.by_rule_group?.buckets || [],
      byMitreTactic: aggs.by_mitre_tactic?.buckets || [],
      source: 'Wazuh Indexer wazuh-alerts-*'
    },
    agents: {
      summary: agentSummary.json?.data || agentSummary.json || {},
      latest: agentItems.map(a => ({
        id: a.id,
        name: a.name,
        ip: a.ip,
        status: a.status,
        version: a.version,
        os: a.os?.name || null,
        lastKeepAlive: a.lastKeepAlive || null
      })),
      source: 'Wazuh Manager API /agents'
    },
    workflow: {
      cases: cases.slice(-20).reverse(),
      incidents: incidents.slice(-20).reverse(),
      actions: actions.slice(-20).reverse(),
      lifecycle: [
        'New',
        'Queued',
        'Triaged',
        'Assigned',
        'Investigating',
        'Containment Required',
        'Response Pending Approval',
        'Response Executed',
        'Monitoring',
        'Resolved',
        'Closed',
        'Post-Incident Review'
      ],
      source: 'CyberSOC workflow store'
    },
    sources: {
      configured: sources,
      discoveredAgents: agentItems.length,
      source: 'CyberSOC source registry + Wazuh agents'
    },
    links: {
      wazuhDashboard: 'http://10.50.35.186:5601/',
      grafana: 'http://10.50.35.186:3002/',
      existingCyberSOC: 'https://10.50.35.186/'
    }
  }, {
    status: warnings.length ? 'partial' : 'live',
    source: ['Wazuh Indexer', 'Wazuh Manager API', 'CyberSOC workflow store'],
    warnings
  });
}

function parseBody(req) {
  return new Promise((resolve) => {
    let raw = '';
    req.on('data', chunk => raw += chunk.toString());
    req.on('end', () => {
      if (!raw) return resolve({});
      try { resolve(JSON.parse(raw)); } catch { resolve({}); }
    });
  });
}

function id(prefix) {
  return `${prefix}-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`;
}

async function handle(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'no-store');

  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const pathname = url.pathname.replace(/^\/cybersoc-api/, '') || '/';

  try {
    if (req.method === 'GET' && pathname === '/health') {
      res.end(JSON.stringify(envelope(publicHealth(), { source: ['CyberSOC API Bridge'] })));
      return;
    }

    if (req.method === 'GET' && pathname === '/overview') {
      res.end(JSON.stringify(await buildOverview()));
      return;
    }

    if (req.method === 'GET' && pathname === '/alerts') {
      const search = await indexer('/wazuh-alerts-*/_search', 'POST', {
        size: 100,
        sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }],
        query: { match_all: {} }
      });
      const warnings = search.ok ? [] : [`Alert search failed HTTP ${search.status}`];
      res.end(JSON.stringify(envelope({ alerts: latestAlertsFromSearch(search) }, { status: warnings.length ? 'partial' : 'live', source: ['Wazuh Indexer'], warnings })));
      return;
    }

    if (req.method === 'GET' && pathname === '/agents') {
      const agents = await wazuh('/agents?limit=200&sort=name');
      const warnings = agents.ok ? [] : [`Agents API failed HTTP ${agents.status}`];
      res.end(JSON.stringify(envelope({
        agents: agents.json?.data?.affected_items || [],
        total: agents.json?.data?.total_affected_items || 0
      }, { status: warnings.length ? 'partial' : 'live', source: ['Wazuh Manager API'], warnings })));
      return;
    }

    if (req.method === 'GET' && pathname === '/cases') {
      res.end(JSON.stringify(envelope({ cases: loadJson('cases.json', []) }, { source: ['CyberSOC workflow store'] })));
      return;
    }

    if (req.method === 'POST' && pathname === '/cases') {
      const body = await parseBody(req);
      const cases = loadJson('cases.json', []);
      const item = {
        id: id('case'),
        title: body.title || body.description || 'Wazuh alert investigation',
        status: body.status || 'Queued',
        severity: body.severity || body.level || 'unknown',
        owner: body.owner || 'Unassigned',
        sourceAlertId: body.alertId || null,
        source: 'Wazuh',
        notes: body.notes ? [{ at: now(), note: body.notes }] : [],
        timeline: [{ at: now(), event: 'Case created from CyberSOC 8088 UI' }],
        createdAt: now(),
        updatedAt: now()
      };
      cases.push(item);
      saveJson('cases.json', cases);
      res.end(JSON.stringify(envelope({ case: item }, { source: ['CyberSOC workflow store'] })));
      return;
    }

    if (req.method === 'GET' && pathname === '/incidents') {
      res.end(JSON.stringify(envelope({ incidents: loadJson('incidents.json', []) }, { source: ['CyberSOC workflow store'] })));
      return;
    }

    if (req.method === 'POST' && pathname === '/incidents') {
      const body = await parseBody(req);
      const incidents = loadJson('incidents.json', []);
      const item = {
        id: id('incident'),
        title: body.title || 'Confirmed security incident',
        status: body.status || 'Incident Confirmed',
        severity: body.severity || 'high',
        caseId: body.caseId || null,
        impact: body.impact || 'Pending assessment',
        containment: body.containment || 'Pending decision',
        recovery: body.recovery || 'Not started',
        postIncidentReview: null,
        timeline: [{ at: now(), event: 'Incident confirmed in CyberSOC 8088 UI' }],
        createdAt: now(),
        updatedAt: now()
      };
      incidents.push(item);
      saveJson('incidents.json', incidents);
      res.end(JSON.stringify(envelope({ incident: item }, { source: ['CyberSOC workflow store'] })));
      return;
    }

    if (req.method === 'GET' && pathname === '/actions') {
      res.end(JSON.stringify(envelope({ actions: loadJson('actions.json', []) }, { source: ['CyberSOC SOAR ledger'] })));
      return;
    }

    if (req.method === 'POST' && pathname === '/actions') {
      const body = await parseBody(req);
      const actions = loadJson('actions.json', []);
      const item = {
        id: id('action'),
        title: body.title || 'SOAR response action',
        status: 'Pending Approval',
        safeMode: true,
        target: body.target || 'Not specified',
        requestedBy: body.requestedBy || 'CyberSOC analyst',
        rollback: body.rollback || 'Manual rollback required',
        createdAt: now(),
        updatedAt: now()
      };
      actions.push(item);
      saveJson('actions.json', actions);
      res.end(JSON.stringify(envelope({ action: item }, { source: ['CyberSOC SOAR ledger'] })));
      return;
    }

    if (req.method === 'GET' && pathname === '/sources') {
      res.end(JSON.stringify(envelope({ sources: loadJson('sources.json', []) }, { source: ['CyberSOC source registry'] })));
      return;
    }

    if (req.method === 'POST' && pathname === '/sources') {
      const body = await parseBody(req);
      const sources = loadJson('sources.json', []);
      const item = {
        id: id('source'),
        name: body.name || 'New source',
        type: body.type || 'syslog',
        vendor: body.vendor || 'unknown',
        host: body.host || '',
        protocol: body.protocol || 'udp',
        port: body.port || 514,
        status: 'Registered in CyberSOC only - configure ingestion in Wazuh',
        createdAt: now(),
        updatedAt: now()
      };
      sources.push(item);
      saveJson('sources.json', sources);
      res.end(JSON.stringify(envelope({ source: item }, { source: ['CyberSOC source registry'] })));
      return;
    }

    res.statusCode = 404;
    res.end(JSON.stringify({ success: false, generatedAt: now(), error: 'Route not found' }));
  } catch (error) {
    res.statusCode = 500;
    res.end(JSON.stringify({
      success: false,
      generatedAt: now(),
      error: error.message,
      truth: { status: 'error', warnings: [error.message] }
    }));
  }
}

ensureDir(DATA_DIR);
for (const [file, fallback] of Object.entries({
  'cases.json': [],
  'incidents.json': [],
  'actions.json': [],
  'sources.json': []
})) {
  const f = dataFile(file);
  if (!fs.existsSync(f)) fs.writeFileSync(f, JSON.stringify(fallback, null, 2));
}

http.createServer(handle).listen(PORT, '0.0.0.0', () => {
  console.log(`CyberSOC command center API listening on ${PORT}`);
});
NODE

echo
echo "=== 7. Write 8088 Command Center UI ==="

cat > "$UI_DIR/index.html" <<'HTML'
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Command Center</title>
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
:root {
  color-scheme: dark;
  --bg: #020617;
  --panel: rgba(15, 23, 42, .94);
  --panel2: rgba(30, 41, 59, .72);
  --line: rgba(148, 163, 184, .18);
  --text: #e2e8f0;
  --muted: #94a3b8;
  --cyan: #22d3ee;
  --green: #22c55e;
  --amber: #f59e0b;
  --red: #ef4444;
  --blue: #60a5fa;
}
* { box-sizing: border-box; }
body {
  margin: 0;
  background:
    radial-gradient(circle at top left, rgba(34,211,238,.16), transparent 35%),
    radial-gradient(circle at top right, rgba(99,102,241,.16), transparent 30%),
    var(--bg);
  color: var(--text);
  font-family: Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
}
.shell { display: grid; grid-template-columns: 280px 1fr; min-height: 100vh; }
.sidebar {
  border-right: 1px solid var(--line);
  background: rgba(2,6,23,.84);
  padding: 22px;
  position: sticky;
  top: 0;
  height: 100vh;
}
.brand { font-weight: 800; font-size: 20px; letter-spacing: .03em; }
.brand span { color: var(--cyan); }
.subtitle { color: var(--muted); font-size: 12px; margin-top: 8px; line-height: 1.5; }
.nav { margin-top: 28px; display: grid; gap: 8px; }
.nav button {
  border: 1px solid transparent;
  background: transparent;
  color: var(--muted);
  text-align: left;
  padding: 12px 14px;
  border-radius: 14px;
  cursor: pointer;
  font-weight: 650;
}
.nav button.active, .nav button:hover {
  background: rgba(34,211,238,.1);
  border-color: rgba(34,211,238,.25);
  color: var(--text);
}
.main { padding: 24px; }
.topbar {
  display:flex;
  align-items:center;
  justify-content:space-between;
  gap:16px;
  margin-bottom:22px;
}
.topbar h1 { margin:0; font-size:26px; }
.statusbar { display:flex; gap:10px; align-items:center; flex-wrap:wrap; }
.badge {
  display:inline-flex;
  align-items:center;
  gap:6px;
  border:1px solid var(--line);
  border-radius:999px;
  padding:6px 10px;
  font-size:12px;
  color:var(--muted);
  background:rgba(15,23,42,.7);
}
.good { color:#86efac; border-color:rgba(34,197,94,.35); background:rgba(34,197,94,.1); }
.warn { color:#fcd34d; border-color:rgba(245,158,11,.35); background:rgba(245,158,11,.1); }
.bad { color:#fca5a5; border-color:rgba(239,68,68,.35); background:rgba(239,68,68,.1); }
.grid { display:grid; gap:16px; }
.cols4 { grid-template-columns: repeat(4, minmax(0, 1fr)); }
.cols3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }
.cols2 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.card {
  background: var(--panel);
  border: 1px solid var(--line);
  border-radius: 22px;
  padding: 18px;
  box-shadow: 0 18px 50px rgba(0,0,0,.24);
}
.card h2, .card h3 { margin: 0 0 10px; }
.kpi .label { color: var(--muted); text-transform: uppercase; letter-spacing: .12em; font-size: 11px; }
.kpi .value { font-size: 34px; font-weight: 850; margin-top: 8px; }
.kpi .source { color: var(--muted); font-size: 12px; margin-top: 8px; }
.table { width:100%; border-collapse:collapse; }
.table th, .table td {
  border-bottom: 1px solid var(--line);
  padding: 12px 10px;
  text-align:left;
  vertical-align: top;
  font-size: 13px;
}
.table th { color: var(--muted); font-size: 11px; text-transform: uppercase; letter-spacing: .12em; }
.actions { display:flex; gap:8px; flex-wrap:wrap; }
.btn {
  border:1px solid rgba(34,211,238,.3);
  background:rgba(34,211,238,.1);
  color:var(--text);
  border-radius:12px;
  padding:9px 12px;
  cursor:pointer;
  font-weight:700;
}
.btn.secondary { border-color:var(--line); background:rgba(148,163,184,.08); color:var(--muted); }
.btn.danger { border-color:rgba(239,68,68,.3); background:rgba(239,68,68,.1); }
.muted { color: var(--muted); }
.stack { display:grid; gap:12px; }
.timeline { display:flex; flex-wrap:wrap; gap:8px; }
.step { padding:8px 10px; border:1px solid var(--line); border-radius:999px; color:var(--muted); font-size:12px; }
.step.live { color:#86efac; border-color:rgba(34,197,94,.35); background:rgba(34,197,94,.09); }
pre {
  white-space: pre-wrap;
  background: rgba(2,6,23,.7);
  border: 1px solid var(--line);
  padding: 14px;
  border-radius: 14px;
  color: var(--muted);
}
input, select {
  width: 100%;
  border: 1px solid var(--line);
  background: rgba(2,6,23,.55);
  color: var(--text);
  padding: 11px 12px;
  border-radius: 12px;
}
.form { display:grid; grid-template-columns: repeat(4, minmax(0,1fr)); gap:10px; align-items:end; }
@media (max-width: 1100px) {
  .shell { grid-template-columns: 1fr; }
  .sidebar { position:relative; height:auto; }
  .cols4, .cols3, .cols2, .form { grid-template-columns: 1fr; }
}
CSS

cat > "$UI_DIR/app.js" <<'JS'
const state = {
  page: location.hash.replace('#','') || 'mission',
  overview: null,
  loading: false,
};

const pages = [
  ['mission', 'Mission Control'],
  ['alerts', 'Alert Console'],
  ['assets', 'Asset Intelligence'],
  ['incidents', 'Incidents & Cases'],
  ['sources', 'Source Health'],
  ['mitre', 'MITRE Coverage'],
  ['executive', 'Executive Dashboard'],
  ['admin', 'Admin / Settings'],
];

async function api(path, opts = {}) {
  const res = await fetch(`/cybersoc-api${path}`, {
    ...opts,
    headers: {
      'Content-Type': 'application/json',
      ...(opts.headers || {})
    }
  });
  return res.json();
}

function h(x) {
  return String(x ?? '').replace(/[&<>"']/g, m => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;'
  }[m]));
}

function setPage(page) {
  state.page = page;
  location.hash = page;
  render();
}

window.addEventListener('hashchange', () => {
  state.page = location.hash.replace('#','') || 'mission';
  render();
});

async function refresh() {
  state.loading = true;
  render();
  try {
    state.overview = await api('/overview');
  } catch (e) {
    state.overview = { success: false, error: e.message };
  }
  state.loading = false;
  render();
}

function badge(text, kind = '') {
  return `<span class="badge ${kind}">${h(text)}</span>`;
}

function kpi(title, value, source, kind = '') {
  return `
    <div class="card kpi">
      <div class="label">${h(title)}</div>
      <div class="value">${h(value)}</div>
      <div class="source">${h(source || '')}</div>
      <div style="margin-top:10px">${badge(kind || 'live', kind === 'error' ? 'bad' : kind === 'partial' ? 'warn' : 'good')}</div>
    </div>
  `;
}

function shell(content) {
  const active = state.page;
  document.getElementById('app').innerHTML = `
    <div class="shell">
      <aside class="sidebar">
        <div class="brand">CyberSOC <span>Command Center</span></div>
        <div class="subtitle">
          Wazuh remains the SIEM backend. This 8088 UI provides SOC workflow, command view, cases, incidents, and executive visibility.
        </div>
        <div class="nav">
          ${pages.map(([id, label]) => `<button class="${active === id ? 'active' : ''}" onclick="setPage('${id}')">${h(label)}</button>`).join('')}
        </div>
        <div style="margin-top:24px" class="stack">
          <a class="btn secondary" href="http://10.50.35.186:5601/" target="_blank">Open Wazuh</a>
          <a class="btn secondary" href="http://10.50.35.186:3002/" target="_blank">Open Grafana</a>
          <a class="btn secondary" href="https://10.50.35.186/" target="_blank">Existing CyberSOC</a>
        </div>
      </aside>
      <main class="main">
        <div class="topbar">
          <div>
            <h1>${h(pages.find(p => p[0] === active)?.[1] || 'CyberSOC')}</h1>
            <div class="muted">Generated: ${h(state.overview?.generatedAt || 'not loaded')}</div>
          </div>
          <div class="statusbar">
            ${badge('Tenant: Default')}
            ${badge('Live Wazuh Backend', 'good')}
            ${badge('Safe Mode: ON', 'warn')}
            <button class="btn" onclick="refresh()">Refresh</button>
          </div>
        </div>
        ${content}
      </main>
    </div>
  `;
}

function sourceWarnings() {
  const warnings = state.overview?.truth?.warnings || [];
  if (!warnings.length) return '';
  return `
    <div class="card" style="margin-bottom:16px">
      <h3>Live Data Warnings</h3>
      <div class="muted">${warnings.map(h).join('<br>')}</div>
    </div>
  `;
}

function pageMission() {
  const d = state.overview?.data || {};
  const p = d.posture || {};
  const health = d.health || {};
  const alerts = d.alerts || {};
  const agents = d.agents || {};

  return `
    ${sourceWarnings()}
    <div class="grid cols4">
      ${kpi('Alerts 24h', p.alerts24h ?? 0, 'Wazuh Indexer wazuh-alerts-*', state.overview?.truth?.status)}
      ${kpi('Active Cases', p.activeCases ?? 0, 'CyberSOC workflow store')}
      ${kpi('Active Incidents', p.activeIncidents ?? 0, 'CyberSOC workflow store')}
      ${kpi('Pending SOAR', p.pendingActions ?? 0, 'CyberSOC SOAR ledger', p.pendingActions ? 'warn' : 'live')}
    </div>

    <div class="grid cols3" style="margin-top:16px">
      <div class="card">
        <h3>Wazuh Health</h3>
        <div class="stack">
          ${badge(`Indexer: ${health.indexer?.status || 'unknown'}`, health.indexer?.status === 'green' || health.indexer?.status === 'yellow' ? 'good' : 'warn')}
          ${badge(`Manager API: ${health.managerApi?.status || 'unknown'}`, health.managerApi?.status === 'online' ? 'good' : 'warn')}
          ${badge(`Alert indices: ${health.indices?.count ?? 0}`, health.indices?.count ? 'good' : 'warn')}
        </div>
        <p class="muted">Sources: Wazuh Indexer and Wazuh Manager API. Secrets are never exposed to browser.</p>
      </div>

      <div class="card">
        <h3>Agent Summary</h3>
        <pre>${h(JSON.stringify(agents.summary || {}, null, 2))}</pre>
      </div>

      <div class="card">
        <h3>Top Rule Groups</h3>
        ${(alerts.byRuleGroup || []).slice(0,8).map(x => `<div class="badge">${h(x.key)}: ${h(x.doc_count)}</div>`).join(' ') || '<p class="muted">No Wazuh rule group data yet.</p>'}
      </div>
    </div>

    <div class="card" style="margin-top:16px">
      <h3>Latest Wazuh Alerts</h3>
      ${alertsTable((alerts.latest || []).slice(0, 10))}
    </div>
  `;
}

function alertsTable(rows) {
  if (!rows.length) return '<p class="muted">No live Wazuh alerts found. Configure agents/syslog sources in Wazuh and refresh.</p>';

  return `
    <table class="table">
      <thead>
        <tr>
          <th>Time</th><th>Level</th><th>Rule</th><th>Agent/Source</th><th>MITRE</th><th>Action</th>
        </tr>
      </thead>
      <tbody>
        ${rows.map(a => `
          <tr>
            <td>${h(a.timestamp || 'N/A')}</td>
            <td>${badge(a.level ?? 'N/A', Number(a.level || 0) >= 12 ? 'bad' : Number(a.level || 0) >= 7 ? 'warn' : '')}</td>
            <td><b>${h(a.description || a.ruleId || 'N/A')}</b><br><span class="muted">${h((a.groups || []).join(', '))}</span></td>
            <td>${h(a.agent?.name || a.location || 'N/A')}<br><span class="muted">${h(a.agent?.ip || '')}</span></td>
            <td>${h(JSON.stringify(a.mitre || {}))}</td>
            <td class="actions">
              <button class="btn" onclick='createCase(${JSON.stringify(a).replace(/'/g, '&apos;')})'>Create Case</button>
            </td>
          </tr>
        `).join('')}
      </tbody>
    </table>
  `;
}

async function createCase(alert) {
  const title = alert.description || `Wazuh alert ${alert.ruleId || ''}`;
  await api('/cases', {
    method: 'POST',
    body: JSON.stringify({
      title,
      alertId: alert.id,
      severity: alert.level,
      notes: `Created from Wazuh alert at ${alert.timestamp || 'unknown time'}`
    })
  });
  alert('Case created.');
  await refresh();
  setPage('incidents');
}

async function createIncident(caseId, title) {
  await api('/incidents', {
    method: 'POST',
    body: JSON.stringify({ caseId, title, severity: 'high' })
  });
  alert('Incident confirmed.');
  await refresh();
}

async function createAction(title) {
  await api('/actions', {
    method: 'POST',
    body: JSON.stringify({ title, target: 'Selected asset/source', rollback: 'Manual rollback required' })
  });
  alert('SOAR action submitted for approval.');
  await refresh();
}

async function addSource() {
  const source = {
    name: document.getElementById('src-name').value,
    vendor: document.getElementById('src-vendor').value,
    type: document.getElementById('src-type').value,
    host: document.getElementById('src-host').value,
    protocol: document.getElementById('src-protocol').value,
    port: Number(document.getElementById('src-port').value || 514),
  };
  await api('/sources', { method: 'POST', body: JSON.stringify(source) });
  alert('Source registered in CyberSOC. Configure actual ingestion in Wazuh.');
  await refresh();
}

function pageAlerts() {
  const alerts = state.overview?.data?.alerts || {};
  return `
    ${sourceWarnings()}
    <div class="card">
      <h3>Live Alert Queue</h3>
      <p class="muted">This is a SOC queue built from Wazuh alerts. Wazuh remains the rule/decoder/indexing backend.</p>
      ${alertsTable(alerts.latest || [])}
    </div>
  `;
}

function pageAssets() {
  const agents = state.overview?.data?.agents || {};
  const rows = agents.latest || [];
  return `
    <div class="grid cols4">
      ${kpi('Wazuh Agents Returned', rows.length, 'Wazuh Manager API /agents')}
      ${kpi('Active', rows.filter(a => a.status === 'active').length, 'Wazuh agent status')}
      ${kpi('Disconnected', rows.filter(a => a.status === 'disconnected').length, 'Wazuh agent status', 'warn')}
      ${kpi('Never Connected', rows.filter(a => a.status === 'never_connected').length, 'Wazuh agent status', 'warn')}
    </div>
    <div class="card" style="margin-top:16px">
      <h3>Endpoint Assets from Wazuh Agents</h3>
      <table class="table">
        <thead><tr><th>Agent</th><th>Status</th><th>IP</th><th>OS</th><th>Version</th><th>Last Keepalive</th></tr></thead>
        <tbody>
          ${rows.map(a => `<tr><td>${h(a.name || a.id)}</td><td>${badge(a.status || 'unknown', a.status === 'active' ? 'good' : 'warn')}</td><td>${h(a.ip)}</td><td>${h(a.os)}</td><td>${h(a.version)}</td><td>${h(a.lastKeepAlive)}</td></tr>`).join('') || '<tr><td colspan="6">No Wazuh agents returned.</td></tr>'}
        </tbody>
      </table>
    </div>
  `;
}

function pageIncidents() {
  const wf = state.overview?.data?.workflow || {};
  return `
    <div class="card">
      <h3>Incident Lifecycle</h3>
      <div class="timeline">
        ${(wf.lifecycle || []).map((x, i) => `<span class="step ${i < 3 ? 'live' : ''}">${h(x)}</span>`).join('')}
      </div>
    </div>

    <div class="grid cols2" style="margin-top:16px">
      <div class="card">
        <h3>Cases</h3>
        <table class="table">
          <thead><tr><th>Case</th><th>Status</th><th>Severity</th><th>Action</th></tr></thead>
          <tbody>
            ${(wf.cases || []).map(c => `<tr><td>${h(c.title)}<br><span class="muted">${h(c.id)}</span></td><td>${badge(c.status, c.status === 'Closed' ? 'good' : 'warn')}</td><td>${h(c.severity)}</td><td><button class="btn" onclick="createIncident('${h(c.id)}','${h(c.title).replace(/'/g, '')}')">Confirm Incident</button></td></tr>`).join('') || '<tr><td colspan="4">No cases yet. Create one from an alert.</td></tr>'}
          </tbody>
        </table>
      </div>

      <div class="card">
        <h3>Confirmed Incidents</h3>
        <table class="table">
          <thead><tr><th>Incident</th><th>Status</th><th>Impact</th><th>Response</th></tr></thead>
          <tbody>
            ${(wf.incidents || []).map(i => `<tr><td>${h(i.title)}<br><span class="muted">${h(i.id)}</span></td><td>${badge(i.status, 'bad')}</td><td>${h(i.impact)}</td><td><button class="btn danger" onclick="createAction('Containment for ${h(i.id)}')">Request Containment</button></td></tr>`).join('') || '<tr><td colspan="4">No confirmed incidents yet.</td></tr>'}
          </tbody>
        </table>
      </div>
    </div>

    <div class="card" style="margin-top:16px">
      <h3>SOAR Approval Queue</h3>
      <table class="table">
        <thead><tr><th>Action</th><th>Status</th><th>Target</th><th>Safe Mode</th></tr></thead>
        <tbody>
          ${(wf.actions || []).map(a => `<tr><td>${h(a.title)}</td><td>${badge(a.status, 'warn')}</td><td>${h(a.target)}</td><td>${h(a.safeMode)}</td></tr>`).join('') || '<tr><td colspan="4">No pending SOAR actions.</td></tr>'}
        </tbody>
      </table>
    </div>
  `;
}

function pageSources() {
  const s = state.overview?.data?.sources || {};
  return `
    <div class="card">
      <h3>Source Onboarding Registry</h3>
      <p class="muted">This registers sources in CyberSOC. Actual event ingestion, agents, syslog listeners, rules and decoders must be configured in Wazuh.</p>
      <div class="form">
        <input id="src-name" placeholder="Source name e.g. Core Firewall">
        <input id="src-vendor" placeholder="Vendor e.g. Fortinet/Sangfor">
        <select id="src-type"><option>syslog</option><option>wazuh-agent</option><option>cloud</option><option>identity</option><option>application</option></select>
        <input id="src-host" placeholder="IP / Hostname">
        <select id="src-protocol"><option>udp</option><option>tcp</option><option>agent</option><option>api</option></select>
        <input id="src-port" placeholder="Port" value="514">
        <button class="btn" onclick="addSource()">Register Source</button>
      </div>
    </div>

    <div class="card" style="margin-top:16px">
      <h3>Registered Sources</h3>
      <table class="table">
        <thead><tr><th>Name</th><th>Type</th><th>Vendor</th><th>Host</th><th>Status</th></tr></thead>
        <tbody>
          ${(s.configured || []).map(x => `<tr><td>${h(x.name)}</td><td>${h(x.type)}</td><td>${h(x.vendor)}</td><td>${h(x.host)}:${h(x.port)}</td><td>${badge(x.status, 'warn')}</td></tr>`).join('') || '<tr><td colspan="5">No sources registered in CyberSOC yet.</td></tr>'}
        </tbody>
      </table>
    </div>
  `;
}

function pageMitre() {
  const a = state.overview?.data?.alerts || {};
  const buckets = a.byMitreTactic || [];
  return `
    <div class="card">
      <h3>MITRE ATT&CK Coverage from Wazuh Alerts</h3>
      <p class="muted">Shown only when Wazuh rules contain MITRE mapping. No fake coverage is generated.</p>
      ${buckets.length ? buckets.map(b => `<div class="badge">${h(b.key)}: ${h(b.doc_count)}</div>`).join(' ') : '<p class="muted">No MITRE tactic data returned yet.</p>'}
    </div>
  `;
}

function pageExecutive() {
  const d = state.overview?.data || {};
  const p = d.posture || {};
  const hth = d.health || {};
  return `
    <div class="grid cols4">
      ${kpi('Current Posture', p.currentPosture || 'Unknown', 'Derived from Wazuh live data')}
      ${kpi('Critical Workload', p.activeIncidents || 0, 'Confirmed CyberSOC incidents')}
      ${kpi('Connector Health', hth.managerApi?.status || 'unknown', 'Wazuh Manager API')}
      ${kpi('Data Truth', state.overview?.truth?.status || 'unknown', 'No demo/fake data policy')}
    </div>
    <div class="card" style="margin-top:16px">
      <h3>Management Summary</h3>
      <p class="muted">
        Wazuh is the backend SIEM engine. CyberSOC 8088 is the operational command layer for alerts, cases, incidents, SOAR approvals, GRC and executive visibility.
      </p>
      <pre>${h(JSON.stringify(state.overview?.truth || {}, null, 2))}</pre>
    </div>
  `;
}

function pageAdmin() {
  return `
    <div class="card">
      <h3>Admin / Platform Settings</h3>
      <p class="muted">Configuration ownership model:</p>
      <table class="table">
        <thead><tr><th>Area</th><th>System of Record</th><th>Notes</th></tr></thead>
        <tbody>
          <tr><td>Agents, syslog, rules, decoders</td><td>Wazuh</td><td>Configure in Wazuh, not browser JS.</td></tr>
          <tr><td>Alert queue and SOC cases</td><td>CyberSOC 8088</td><td>Uses live Wazuh alerts as input.</td></tr>
          <tr><td>SOAR approvals</td><td>CyberSOC 8088</td><td>Safe mode ON. Execution should require backend approval.</td></tr>
          <tr><td>Executive dashboard</td><td>CyberSOC 8088</td><td>Aggregates live Wazuh + workflow state.</td></tr>
        </tbody>
      </table>
    </div>

    <div class="card" style="margin-top:16px">
      <h3>API Health</h3>
      <button class="btn" onclick="window.open('/cybersoc-api/health','_blank')">Open Health JSON</button>
      <button class="btn secondary" onclick="window.open('/cybersoc-api/overview','_blank')">Open Overview JSON</button>
    </div>
  `;
}

function render() {
  if (!state.overview && !state.loading) {
    shell('<div class="card"><h3>Loading CyberSOC Command Center...</h3></div>');
    refresh();
    return;
  }

  if (state.loading) {
    shell('<div class="card"><h3>Refreshing live Wazuh data...</h3></div>');
    return;
  }

  let content = '';
  if (state.page === 'mission') content = pageMission();
  else if (state.page === 'alerts') content = pageAlerts();
  else if (state.page === 'assets') content = pageAssets();
  else if (state.page === 'incidents') content = pageIncidents();
  else if (state.page === 'sources') content = pageSources();
  else if (state.page === 'mitre') content = pageMitre();
  else if (state.page === 'executive') content = pageExecutive();
  else if (state.page === 'admin') content = pageAdmin();
  else content = pageMission();

  shell(content);
}

render();
JS

cat > "$UI_DIR/nginx-standalone.conf" <<'NGINX'
worker_processes auto;

events {
  worker_connections 1024;
}

http {
  include /etc/nginx/mime.types;
  default_type application/octet-stream;

  sendfile on;
  keepalive_timeout 65;

  server {
    listen 80 default_server;
    server_name _;

    absolute_redirect off;
    port_in_redirect off;
    server_name_in_redirect off;

    root /usr/share/nginx/html;
    index index.html;

    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
    add_header Referrer-Policy strict-origin-when-cross-origin always;
    add_header Cache-Control "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0" always;

    location = /healthz {
      add_header Content-Type text/plain;
      return 200 "cybersoc-command-center-ui ok\n";
    }

    location /cybersoc-api/ {
      proxy_pass http://cybersoc-command-center-api:8099/;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_connect_timeout 10s;
      proxy_send_timeout 120s;
      proxy_read_timeout 120s;
    }

    location / {
      try_files $uri $uri/ /index.html;
    }
  }
}
NGINX

echo
echo "=== 8. Write Docker Compose ==="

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
      WAZUH_API_URL: "https://cybersoc-wazuh-manager-1:55000"
      INDEXER_URL: "https://cybersoc-platform-wazuh-indexer-1:9200"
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
echo "=== 9. Write rollback script ==="

cat > rollback-cybersoc-command-center.sh <<ROLLBACK
#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

echo "Rolling back CyberSOC command center deployment from backup:"
echo "$BACKUP_DIR"

docker rm -f "$API_CONTAINER" "$UI_CONTAINER" 2>/dev/null || true

if [ -d "$BACKUP_DIR/$API_DIR.bak" ]; then
  rm -rf "$API_DIR"
  cp -a "$BACKUP_DIR/$API_DIR.bak" "$API_DIR"
fi

if [ -d "$BACKUP_DIR/$UI_DIR.bak" ]; then
  rm -rf "$UI_DIR"
  cp -a "$BACKUP_DIR/$UI_DIR.bak" "$UI_DIR"
fi

if [ -f "$BACKUP_DIR/$COMPOSE_FILE.bak" ]; then
  cp "$BACKUP_DIR/$COMPOSE_FILE.bak" "$COMPOSE_FILE"
fi

echo "Rollback files restored. Re-run your previous UI compose if needed."
ROLLBACK

chmod +x rollback-cybersoc-command-center.sh

echo
echo "=== 10. Deploy containers ==="

docker rm -f "$API_CONTAINER" "$UI_CONTAINER" 2>/dev/null || true

docker compose -f "$COMPOSE_FILE" up -d

echo "Waiting for startup..."
sleep 20

echo
echo "=== 11. Verify API and UI ==="

echo "--- containers ---"
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'cybersoc-command|8088|wazuh|manager|indexer' || true

echo
echo "--- UI health ---"
curl -s -i http://127.0.0.1:8088/healthz | head -20 || true

echo
echo "--- API health ---"
curl -s -i http://127.0.0.1:8088/cybersoc-api/health | head -40 || true

echo
echo "--- API overview preview ---"
curl -s http://127.0.0.1:8088/cybersoc-api/overview | head -c 2500 || true
echo

echo
echo "=== 12. Secret exposure sanity check ==="

if curl -s http://127.0.0.1:8088/cybersoc-api/health | grep -Ei 'password|token|secret' >/tmp/cybersoc-secret-health.txt; then
  echo "WARN: sensitive keyword found in health output. Review:"
  cat /tmp/cybersoc-secret-health.txt
else
  echo "PASS: health endpoint does not expose obvious secrets."
fi

cp "$LOG" "$LATEST"

cat > "$OUT_DIR/command-center-summary-latest.txt" <<SUMMARY
CyberSOC Command Center deployment summary

8088 UI:
http://10.50.35.186:8088/

CyberSOC API:
http://10.50.35.186:8088/cybersoc-api/health
http://10.50.35.186:8088/cybersoc-api/overview

Wazuh Dashboard:
http://10.50.35.186:5601/

Role split:
- Wazuh receives telemetry, agents, syslog, rules, decoders, alerts and indexing.
- CyberSOC 8088 provides SOC mission control, cases, incidents, SOAR approval queue, source registry, executive dashboard and workflow.

No fake data policy:
- If Wazuh has no alerts, agents or MITRE data, the UI shows empty/partial state.
- Cases/incidents/SOAR actions are stored locally under:
  cybersoc-command-center-data/

Rollback:
./rollback-cybersoc-command-center.sh

Log:
$LATEST

Backup:
$BACKUP_DIR
SUMMARY

echo
echo "============================================================"
echo "Deployment completed."
echo
echo "Open:"
echo "http://10.50.35.186:8088/"
echo
echo "Summary:"
echo "$OUT_DIR/command-center-summary-latest.txt"
echo
echo "Rollback:"
echo "./rollback-cybersoc-command-center.sh"
echo
echo "Log:"
echo "$LATEST"
echo "Backup:"
echo "$BACKUP_DIR"
echo "============================================================"
