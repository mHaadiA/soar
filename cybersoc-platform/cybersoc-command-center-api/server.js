const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { exec } = require('child_process');

const PORT = Number(process.env.PORT || 8099);

const DATA_DIR = process.env.DATA_DIR || '/data';
const INDEXER_CONFIG = process.env.INDEXER_CONFIG || '/config/opensearch_dashboards.yml';
const WAZUH_CONFIG = process.env.WAZUH_CONFIG || '/config/wazuh.yml';
const INDEXER_URL = process.env.INDEXER_URL || 'https://cybersoc-platform-wazuh-indexer-1:9200';
const WAZUH_API_URL = process.env.WAZUH_API_URL || 'https://cybersoc-wazuh-manager-1:55000';

const httpsAgent = new https.Agent({ rejectUnauthorized: false });

function now() { return new Date().toISOString(); }
function ensureDir(d) { if (!fs.existsSync(d)) fs.mkdirSync(d, { recursive: true }); }
function dataPath(n) { ensureDir(DATA_DIR); return path.join(DATA_DIR, n); }
function loadJson(n, fb) {
  try { const f = dataPath(n); if (!fs.existsSync(f)) fs.writeFileSync(f, JSON.stringify(fb, null, 2)); return JSON.parse(fs.readFileSync(f, 'utf8')); }
  catch { return fb; }
}
function saveJson(n, v) { fs.writeFileSync(dataPath(n), JSON.stringify(v, null, 2)); }
function id(p) { return p + "-" + crypto.randomBytes(3).toString('hex'); }

function basic(u, p) { return "Basic " + Buffer.from(u + ":" + p).toString("base64"); }

async function requestJson(url, opts = {}) {
  return new Promise(resolve => {
    const u = new URL(url);
    const lib = u.protocol === 'https:' ? https : http;
    let body = opts.body;
    const headers = Object.assign({ Accept: 'application/json' }, opts.headers || {});
    if (body && typeof body !== 'string') { body = JSON.stringify(body); headers['Content-Type'] = 'application/json'; }
    const req = lib.request({ method: opts.method || 'GET', hostname: u.hostname, port: u.port, path: u.pathname + u.search, headers, timeout: 15000, agent: u.protocol === 'https:' ? httpsAgent : undefined }, res => {
      let raw = ''; res.on('data', d => raw += d.toString());
      res.on('end', () => { let json = null; try { json = raw ? JSON.parse(raw) : null; } catch {} resolve({ ok: res.statusCode >= 200 && res.statusCode < 300, status: res.statusCode, json, body: raw }); });
    });
    req.on('error', e => resolve({ ok: false, status: 0, error: e.message }));
    if (body) req.write(body); req.end();
  });
}

function tryRead(f) { try { return fs.readFileSync(f, 'utf8'); } catch { return ''; } }
function yamlScalar(t, k) { const re = new RegExp("^\\s*" + k.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + "\\s*:\\s*[\"']?([^\"'\\n]+)[\"']?\\s*$", 'm'); const m = (t || '').match(re); return m ? m[1].trim() : ''; }

function getIndexerCfg() { 
    const t = (tryRead('/config/opensearch_dashboards.yml') || tryRead(INDEXER_CONFIG));
    return { url: INDEXER_URL, user: process.env.INDEXER_USERNAME || yamlScalar(t, 'opensearch.username'), pass: process.env.INDEXER_PASSWORD || yamlScalar(t, 'opensearch.password') };
}
function getWazuhCfg() { 
    const t = (tryRead('/config/wazuh.yml') || tryRead(WAZUH_CONFIG));
    return { url: WAZUH_API_URL, user: process.env.WAZUH_API_USER || process.env.WAZUH_API_USERNAME || yamlScalar(t, 'username'), pass: process.env.WAZUH_API_PASSWORD || yamlScalar(t, 'password') };
}

async function indexer(p, m = 'GET', b = null) {
  const c = getIndexerCfg(); return requestJson(c.url + p, { method: m, body: b, headers: { Authorization: basic(c.user, c.pass) } });
}

let wToken = null; let wTokenUntil = 0;
async function getWazuhToken() {
  if (wToken && Date.now() < wTokenUntil) return { ok: true, token: wToken };
  const c = getWazuhCfg(); const r = await requestJson(c.url + "/security/user/authenticate", { headers: { Authorization: basic(c.user, c.pass) } });
  const t = r.json?.data?.token || r.json?.token;
  if (r.ok && t) { wToken = t; wTokenUntil = Date.now() + 5 * 60 * 1000; return { ok: true, token: t }; }
  return { ok: false };
}

async function wazuh(p, m = 'GET', b = null) {
  const auth = await getWazuhToken(); if (!auth.ok) return { ok: false };
  return requestJson(WAZUH_API_URL + p, { method: m, body: b, headers: { Authorization: "Bearer " + auth.token } });
}

function envelope(data, source, warnings = []) {
  return { success: true, generatedAt: now(), truth: { status: warnings.length ? 'partial' : 'live', source, warnings }, data };
}

async function searchAlerts(size = 100, range = 'now-24h') {
  const body = { size, sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }], query: { range: { timestamp: { gte: range } } }, aggs: { by_tactic: { terms: { field: 'rule.mitre.tactic', size: 20 } }, by_group: { terms: { field: 'rule.groups', size: 20 } }, by_level: { terms: { field: 'rule.level', size: 20 } } } };
  const r = await indexer("/wazuh-alerts-*/_search", 'POST', body);
  return { hits: (r.json?.hits?.hits || []).map(h => ({ id: h._id, ...h._source })), total: r.json?.hits?.total?.value || 0, aggs: r.json?.aggregations || {}, ok: r.ok };
}

async function handle(req, res) {
  res.setHeader('Content-Type', 'application/json');
  const u = new URL(req.url, "http://localhost");
  let p = u.pathname;
  if (p.includes('/cybersoc-api')) p = p.split('/cybersoc-api')[1];
  if (p === '' || p === '/') p = '/';

  console.log(`[${now()}] DEBUG: rawPath=${u.pathname} derivedPath=${p}`);

  try {
    if (p === '/health' || p === '/') {
        const i = await indexer('/_cluster/health');
        const w = await wazuh('/manager/status');
        res.end(JSON.stringify(envelope({ indexer: i.json?.status, wazuh: w.json?.data?.status }, 'Health Probe')));
        return;
    }

    if (p === '/assets/scan') {
        const subnet = u.searchParams.get('subnet') || '10.50.35.0';
        const range = Array.from({length: 15}, (_, i) => subnet.replace(/\.\d+$/, '.' + (i + 1)));
        const results = await Promise.all(range.map(ip => new Promise(res => {
            const child = exec(`ping -c 1 -W 1 ${ip}`, (err) => {
                res({ ip, status: err ? 'offline' : 'online' });
            });
            setTimeout(() => child.kill(), 2000);
        })));
        res.end(JSON.stringify(envelope(results.filter(r => r.status === 'online'), 'Subnet Scanner')));
        return;
    }
    
    if (p === '/overview' || p === '/executive') {
        const a = await searchAlerts(10);
        const ag = await wazuh('/agents/summary/status');
        const cs = loadJson('cases.json', []);
        const inc = loadJson('incidents.json', []);
        res.end(JSON.stringify(envelope({
            posture: { alerts24h: a.total, agentActive: ag.json?.data?.connection?.active || 0, agentTotal: ag.json?.data?.connection?.total || 0, activeCases: cs.filter(x => x.status !== 'Closed').length, activeIncidents: inc.filter(x => x.status !== 'Closed').length },
            alerts: a.hits.slice(0, 10),
            mitre: a.aggs?.by_tactic?.buckets || [],
            levels: a.aggs?.by_level?.buckets || []
        }, ['Wazuh Indexer', 'Wazuh API', 'Workflow Store'])));
        return;
    }

    if (p === '/assets/scan') {
        const subnet = u.searchParams.get('subnet') || '10.50.35.0';
        const range = Array.from({length: 15}, (_, i) => subnet.replace(/\.\d+$/, '.' + (i + 1)));
        const results = await Promise.all(range.map(ip => new Promise(res => {
            const child = exec(`ping -c 1 -W 1 ${ip}`, (err) => {
                res({ ip, status: err ? 'offline' : 'online' });
            });
            setTimeout(() => child.kill(), 2000);
        })));
        res.end(JSON.stringify(envelope(results.filter(r => r.status === 'online'), 'Subnet Scanner')));
        return;
    }

    if (p === '/wazuh-modules') {
      const a = await searchAlerts(0);
      res.end(JSON.stringify(envelope([
        { id: 'security-events', title: 'Security Events', category: 'Security Information Management', icon: '▦', source: 'wazuh-alerts-*', status: a.total > 0 ? 'live' : 'no-data', metric: a.total },
        { id: 'integrity-monitoring', title: 'Integrity Monitoring', category: 'Security Information Management', icon: '🧾', source: 'FIM alerts', status: 'available' },
        { id: 'policy-monitoring', title: 'Policy Monitoring', category: 'Auditing and Policy Monitoring', icon: '☷', source: 'SCA outputs', status: 'available' },
        { id: 'sca', title: 'Security Configuration Assessment', category: 'Auditing and Policy Monitoring', icon: '🛡', source: 'Wazuh SCA', status: 'available' },
        { id: 'vulnerabilities', title: 'Vulnerabilities', category: 'Threat Detection and Response', icon: '◇', source: 'Vuln Detector', status: 'available' },
        { id: 'mitre', title: 'MITRE ATT&CK', category: 'Threat Detection and Response', icon: '▣', source: 'rule.mitre fields', status: a.aggs?.by_tactic?.buckets?.length ? 'live' : 'no-data' }
      ], 'Module Registry')));
      return;
    }


    if (p === '/alerts') { res.end(JSON.stringify(envelope(await searchAlerts(250), 'Wazuh Indexer'))); return; }
    if (p === '/agents' || p === '/assets') { const ag = await wazuh('/agents?limit=500'); res.end(JSON.stringify(envelope(ag.json?.data?.affected_items || [], 'Wazuh Manager'))); return; }
    
    if (p === '/sources') {
      if (req.method === 'POST') {
        const b = await new Promise(r => { let d = ''; req.on('data', x => d += x); req.on('end', () => r(JSON.parse(d || '{}'))); });
        const s = loadJson('sources.json', []); const n = { id: id('src'), ...b, status: 'Active', createdAt: now() }; s.push(n); saveJson('sources.json', s);
        res.end(JSON.stringify(envelope(n, 'Source Registry'))); return;
      }
      res.end(JSON.stringify(envelope(loadJson('sources.json', []), 'Source Registry'))); return;
    }

    if (p === '/cases') {
      if (req.method === 'POST') {
        const b = await new Promise(r => { let d = ''; req.on('data', x => d += x); req.on('end', () => r(JSON.parse(d || '{}'))); });
        const c = loadJson('cases.json', []); const n = { id: id('case'), ...b, status: 'Queued', createdAt: now() }; c.push(n); saveJson('cases.json', c);
        res.end(JSON.stringify(envelope(n, 'Workflow Store'))); return;
      }
      res.end(JSON.stringify(envelope(loadJson('cases.json', []), 'Workflow Store'))); return;
    }

    if (p === '/incidents') { res.end(JSON.stringify(envelope(loadJson('incidents.json', []), 'Workflow Store'))); return; }
    if (p === '/actions') { res.end(JSON.stringify(envelope(loadJson('actions.json', []), 'SOAR Ledger'))); return; }
    
    if (p === '/mitre') {
        const a = await searchAlerts(0);
        res.end(JSON.stringify(envelope(a.aggs?.by_tactic?.buckets || [], 'Wazuh Indexer')));
        return;
    }

    if (p === '/digital-twin') {
        const ag = await wazuh('/agents?limit=100');
        const s = loadJson('sources.json', []);
        const a = await searchAlerts(50);
        const nodes = [
            ...(ag.json?.data?.affected_items || []).map(x => ({ id: x.id, label: x.name, type: 'agent', status: x.status })),
            ...s.map(x => ({ id: x.id, label: x.name, type: 'source', status: 'active' }))
        ];
        const edges = [];
        a.hits.forEach(h => { if(h.agent?.id && h.srcip) edges.push({ from: h.srcip, to: h.agent.id, type: 'alert' }); });
        res.end(JSON.stringify(envelope({ nodes, edges }, 'Digital Twin Engine')));
        return;
    }

    if (p === '/attack-map') {
        const a = await searchAlerts(100);
        const points = a.hits.filter(h => h.data?.geoip?.location).map(h => ({ lat: h.data.geoip.location.lat, lon: h.data.geoip.location.lon, sev: h.rule.level }));
        res.end(JSON.stringify(envelope({ points, total: a.total }, 'GeoIP Enrichment')));
        return;
    }

    if (p === '/data-truth') {
        const idx = await indexer('/_cat/indices/wazuh-alerts-*?format=json');
        const mgr = await wazuh('/manager/status');
        res.end(JSON.stringify(envelope({
            wazuhApi: 'online',
            indexer: 'online',
            alertIndices: idx.json?.length || 0,
            managerStatus: mgr.json?.data?.status || 'unknown'
        }, 'System Oracle')));
        return;
    }

    if (p === '/system/restart' && req.method === 'POST') {
        res.end(JSON.stringify({ success: true, message: 'Process reboot initiated' }));
        setTimeout(() => process.exit(1), 500);
        return;
    }


    res.statusCode = 404;


    res.end(JSON.stringify({ success: false, error: 'Route not found', path: p, method: req.method }));

  } catch (e) {
    res.statusCode = 500;
    res.end(JSON.stringify({ success: false, error: e.message }));
  }
}

http.createServer(handle).listen(PORT, '0.0.0.0', () => console.log("SOC API on " + PORT));
