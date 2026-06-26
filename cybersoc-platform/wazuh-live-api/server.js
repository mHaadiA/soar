const http = require('http');
const https = require('https');
const fs = require('fs');

const PORT = Number(process.env.PORT || 8099);
const INDEXER_CONFIG = process.env.INDEXER_CONFIG || '/config/opensearch_dashboards.yml';
const WAZUH_CONFIG = process.env.WAZUH_CONFIG || '/config/wazuh.yml';
const DASHBOARD_HEALTH_URL = process.env.DASHBOARD_HEALTH_URL || 'http://cybersoc-wazuh-dashboard-1:5601/';
const WAZUH_DASHBOARD_URL = process.env.WAZUH_DASHBOARD_URL || 'http://10.50.35.186:5601/';
const GRAFANA_URL = process.env.GRAFANA_URL || 'http://10.50.35.186:3002/';
const EXISTING_UI_URL = process.env.EXISTING_UI_URL || 'https://10.50.35.186/';
const HEALTHY_DASHBOARD_CODES = new Set([200, 302, 401]);

const insecureAgent = new https.Agent({ rejectUnauthorized: false });

function now() {
  return new Date().toISOString();
}

function safeError(error) {
  return error && error.message ? error.message : String(error);
}

function truncate(value, limit = 180) {
  return String(value || '').replace(/\s+/g, ' ').trim().slice(0, limit);
}

function readFile(path) {
  try {
    return fs.readFileSync(path, 'utf8');
  } catch {
    return '';
  }
}

function extractQuotedOrPlain(text, key) {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const re = new RegExp(`^\\s*${escaped}\\s*:\\s*["']?([^"'\\n]+)["']?\\s*$`, 'm');
  const match = text.match(re);
  return match ? match[1].trim() : '';
}

function parseIndexerConfig() {
  const text = readFile(INDEXER_CONFIG);
  const hostsMatch = text.match(/opensearch\.hosts\s*:\s*\[\s*["']([^"']+)["']/);

  return {
    host: hostsMatch ? hostsMatch[1] : 'https://cybersoc-platform-wazuh-indexer-1:9200',
    username: extractQuotedOrPlain(text, 'opensearch.username'),
    password: extractQuotedOrPlain(text, 'opensearch.password'),
  };
}

function parseWazuhConfig() {
  const text = readFile(WAZUH_CONFIG);
  const url = extractQuotedOrPlain(text, 'url');
  const port = extractQuotedOrPlain(text, 'port') || '55000';

  return {
    baseUrl: `${url}:${port}`,
    username: extractQuotedOrPlain(text, 'username'),
    password: extractQuotedOrPlain(text, 'password'),
    pattern: extractQuotedOrPlain(text, 'pattern') || 'wazuh-alerts-*',
  };
}

function parseJson(body) {
  if (!body) return null;

  try {
    return JSON.parse(body);
  } catch {
    return null;
  }
}

function request(url, options = {}) {
  return new Promise((resolve) => {
    const target = new URL(url);
    const lib = target.protocol === 'https:' ? https : http;
    const req = lib.request(
      {
        method: options.method || 'GET',
        hostname: target.hostname,
        port: target.port,
        path: `${target.pathname}${target.search}`,
        headers: options.headers || {},
        agent: target.protocol === 'https:' ? insecureAgent : undefined,
        timeout: options.timeout || 10000,
      },
      (res) => {
        let body = '';
        res.on('data', (chunk) => {
          body += chunk.toString();
        });
        res.on('end', () => {
          resolve({
            ok: res.statusCode >= 200 && res.statusCode < 300,
            status: res.statusCode,
            headers: res.headers || {},
            body,
            json: parseJson(body),
          });
        });
      }
    );

    req.on('timeout', () => {
      req.destroy(new Error('request timeout'));
    });

    req.on('error', (error) => {
      resolve({
        ok: false,
        status: 0,
        error: safeError(error),
        headers: {},
        body: '',
        json: null,
      });
    });

    if (options.body) {
      req.write(options.body);
    }

    req.end();
  });
}

function basicAuth(username, password) {
  return `Basic ${Buffer.from(`${username}:${password}`).toString('base64')}`;
}

async function indexerRequest(path, options = {}) {
  const cfg = parseIndexerConfig();
  const headers = {
    Accept: 'application/json',
    Authorization: basicAuth(cfg.username, cfg.password),
    ...(options.headers || {}),
  };

  return request(`${cfg.host}${path}`, {
    method: options.method || 'GET',
    headers,
    body: options.body || '',
    timeout: options.timeout || 10000,
  });
}

async function indexerGet(path) {
  return indexerRequest(path);
}

async function indexerPost(path, payload) {
  return indexerRequest(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
}

async function getWazuhToken() {
  const cfg = parseWazuhConfig();
  const response = await request(`${cfg.baseUrl}/security/user/authenticate`, {
    headers: {
      Accept: 'application/json',
      Authorization: basicAuth(cfg.username, cfg.password),
    },
  });

  const tokenFromJson = response.json?.data?.token || response.json?.token || null;
  const tokenFromRaw = !tokenFromJson && response.ok ? String(response.body || '').trim() : null;
  const token = tokenFromJson || tokenFromRaw || null;

  return {
    ok: response.ok && Boolean(token),
    status: response.status,
    token,
    error: response.error || (!response.ok ? truncate(response.body) : ''),
  };
}

async function wazuhGet(path) {
  const cfg = parseWazuhConfig();
  const auth = await getWazuhToken();

  if (!auth.ok) {
    return {
      ok: false,
      status: auth.status,
      error: auth.error || 'Wazuh API authentication failed',
      body: '',
      json: null,
    };
  }

  return request(`${cfg.baseUrl}${path}`, {
    headers: {
      Accept: 'application/json',
      Authorization: `Bearer ${auth.token}`,
    },
  });
}

function toArray(value) {
  return Array.isArray(value) ? value : [];
}

function asNumber(value) {
  const number = Number(value);
  return Number.isFinite(number) ? number : 0;
}

function isoOrNull(value) {
  if (!value) return null;
  const stamp = new Date(value);
  return Number.isNaN(stamp.getTime()) ? null : stamp.toISOString();
}

function ageMinutes(timestamp) {
  const stamp = isoOrNull(timestamp);
  if (!stamp) return null;
  return Math.max(0, Math.round((Date.now() - new Date(stamp).getTime()) / 60000));
}

function statusFromWarnings(warnings, fallback = 'live') {
  if (warnings.length) return 'partial';
  return fallback;
}

function freshnessFromTimestamp(timestamp) {
  const age = ageMinutes(timestamp);

  if (age === null) {
    return { status: 'empty', ageMinutes: null, label: 'No live alerts observed yet' };
  }
  if (age <= 15) {
    return { status: 'live', ageMinutes: age, label: `${age}m old` };
  }
  if (age <= 1440) {
    return { status: 'fresh', ageMinutes: age, label: `${age}m old` };
  }
  return { status: 'partial', ageMinutes: age, label: `${age}m old` };
}

function buildMeta(source, endpointChecked, status, warnings = []) {
  return {
    source,
    endpointChecked,
    generatedAt: now(),
    status,
    warnings,
  };
}

function responseEnvelope(data, warnings = [], sourceServices = ['wazuh-indexer', 'wazuh-manager-api', 'wazuh-dashboard']) {
  return {
    success: true,
    generatedAt: now(),
    freshness: {
      status: statusFromWarnings(warnings, 'live'),
      warnings,
    },
    sourceServices,
    data,
  };
}

function errorEnvelope(statusCode, error, warnings = []) {
  return {
    success: false,
    generatedAt: now(),
    freshness: {
      status: 'error',
      warnings,
    },
    error: truncate(error),
    statusCode,
  };
}

function normalizeAlertHit(hit) {
  const source = hit && hit._source ? hit._source : {};
  const groups = toArray(source.rule && source.rule.groups);

  return {
    id: hit && hit._id ? hit._id : null,
    timestamp: isoOrNull(source.timestamp),
    agentName: source.agent && source.agent.name ? source.agent.name : null,
    agentId: source.agent && source.agent.id ? source.agent.id : null,
    ruleId: source.rule && source.rule.id ? source.rule.id : null,
    ruleLevel: source.rule && source.rule.level !== undefined ? asNumber(source.rule.level) : null,
    ruleDescription: source.rule && source.rule.description ? source.rule.description : null,
    ruleGroups: groups,
    location: source.location || null,
  };
}

function extractBuckets(aggregation) {
  return toArray(aggregation && aggregation.buckets).map((bucket) => ({
    key: bucket.key_as_string || String(bucket.key),
    docCount: asNumber(bucket.doc_count),
    maxSeverity: bucket.max_level && bucket.max_level.value !== null ? asNumber(bucket.max_level.value) : null,
  }));
}

function extractTerms(aggregation) {
  return toArray(aggregation && aggregation.buckets).map((bucket) => ({
    key: String(bucket.key),
    count: asNumber(bucket.doc_count),
  }));
}

function summarizeIndices(list) {
  const indices = toArray(list);
  const names = indices.map((item) => item.index).filter(Boolean);
  const docs = indices.reduce((sum, item) => sum + asNumber(item['docs.count']), 0);

  return {
    count: names.length,
    totalDocuments: docs,
    names: names.slice(0, 12),
  };
}

function extractAgentItems(responseJson) {
  return toArray(responseJson?.data?.affected_items || responseJson?.data?.items || responseJson?.affected_items || responseJson?.items);
}

function extractAgentSummary(summaryJson, agentItems) {
  const data = summaryJson?.data || summaryJson || {};
  const direct = data.affected_items ? data.affected_items[0] || {} : data;
  const total =
    asNumber(direct.total) ||
    asNumber(direct.total_affected_items) ||
    asNumber(data.total_affected_items) ||
    agentItems.length;
  const active = asNumber(direct.active) || asNumber(direct.active_agents);
  const disconnected = asNumber(direct.disconnected) || asNumber(direct.disconnected_agents);
  const neverConnected =
    asNumber(direct['never connected']) ||
    asNumber(direct.never_connected) ||
    asNumber(direct.neverConnected);

  return {
    total,
    active,
    disconnected,
    neverConnected,
  };
}

async function getDashboardCheck() {
  const response = await request(DASHBOARD_HEALTH_URL, {
    headers: { Accept: 'text/html,application/json;q=0.9,*/*;q=0.8' },
  });
  const warnings = [];
  let status = 'error';

  if (HEALTHY_DASHBOARD_CODES.has(response.status)) {
    const body = String(response.body || '').toLowerCase();
    if (body.includes('server is not ready yet')) {
      warnings.push('Dashboard responded but still reports not ready');
      status = 'partial';
    } else {
      status = 'live';
    }
  } else if (response.status > 0) {
    warnings.push(`Dashboard HTTP ${response.status}`);
    status = 'partial';
  } else {
    warnings.push(response.error || 'Dashboard unreachable');
  }

  return {
    meta: buildMeta('Wazuh Dashboard', 'GET /', status, warnings),
    data: {
      httpStatus: response.status,
      reachable: HEALTHY_DASHBOARD_CODES.has(response.status) && warnings.length === 0,
      publicUrl: WAZUH_DASHBOARD_URL,
    },
  };
}

async function getHealthDataset() {
  const warnings = [];

  const [cluster, nodes, managerStatus, dashboard] = await Promise.all([
    indexerGet('/_cluster/health'),
    indexerGet('/_nodes/_all/http'),
    wazuhGet('/manager/status'),
    getDashboardCheck(),
  ]);

  const indexerWarnings = [];
  if (!cluster.ok) {
    indexerWarnings.push(`Indexer cluster health HTTP ${cluster.status || 0}${cluster.error ? `: ${truncate(cluster.error)}` : ''}`);
  }

  const managerWarnings = [];
  if (!managerStatus.ok) {
    managerWarnings.push(`Manager API HTTP ${managerStatus.status || 0}${managerStatus.error ? `: ${truncate(managerStatus.error)}` : ''}`);
  }

  warnings.push(...indexerWarnings, ...managerWarnings, ...dashboard.meta.warnings);

  const indexerStatus = !cluster.ok
    ? 'error'
    : ['green', 'yellow'].includes(String(cluster.json?.status || '').toLowerCase())
      ? 'live'
      : 'partial';

  const managerStateData = managerStatus.json?.data || managerStatus.json || {};

  return {
    warnings,
    data: {
      service: 'cybersoc-wazuh-live-api',
      checks: {
        indexer: {
          meta: buildMeta('Wazuh Indexer', 'GET /_cluster/health', indexerStatus, indexerWarnings),
          clusterStatus: cluster.json?.status || null,
          nodeCount: asNumber(cluster.json?.number_of_nodes),
          activeShards: asNumber(cluster.json?.active_shards),
          httpStatus: cluster.status,
          authProtected: cluster.status === 401 ? true : null,
          discoveredNodes: Object.keys(nodes.json?.nodes || {}).length || null,
        },
        managerApi: {
          meta: buildMeta('Wazuh Manager API', 'GET /manager/status', managerStatus.ok ? 'live' : 'partial', managerWarnings),
          httpStatus: managerStatus.status,
          reachable: managerStatus.ok,
          state: managerStateData || null,
        },
        dashboard: {
          ...dashboard.data,
          meta: dashboard.meta,
        },
      },
    },
  };
}

async function countAlerts(pattern, query) {
  return indexerPost(`/${pattern}/_count?allow_no_indices=true&ignore_unavailable=true`, { query });
}

async function getAlertDataset() {
  const cfg = parseWazuhConfig();
  const pattern = cfg.pattern || 'wazuh-alerts-*';
  const warnings = [];

  const aggregationBody = {
    size: 20,
    track_total_hits: true,
    sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }],
    _source: [
      'timestamp',
      'agent.id',
      'agent.name',
      'location',
      'rule.id',
      'rule.level',
      'rule.description',
      'rule.groups',
    ],
    query: {
      range: {
        timestamp: { gte: 'now-7d' },
      },
    },
    aggs: {
      severity_distribution: {
        terms: {
          field: 'rule.level',
          size: 16,
          order: { _key: 'desc' },
        },
      },
      top_rule_groups: {
        terms: {
          field: 'rule.groups',
          size: 12,
        },
      },
      top_agents: {
        terms: {
          field: 'agent.name',
          size: 12,
        },
      },
      hourly_activity: {
        date_histogram: {
          field: 'timestamp',
          fixed_interval: '1h',
          min_doc_count: 0,
        },
        aggs: {
          max_level: {
            max: { field: 'rule.level' },
          },
        },
      },
    },
  };

  const alertWindowQuery = { range: { timestamp: { gte: 'now-24h' } } };
  const alertWeekQuery = { range: { timestamp: { gte: 'now-7d' } } };
  const criticalQuery = {
    bool: {
      filter: [
        { range: { timestamp: { gte: 'now-24h' } } },
        { range: { 'rule.level': { gte: 12 } } },
      ],
    },
  };
  const highQuery = {
    bool: {
      filter: [
        { range: { timestamp: { gte: 'now-24h' } } },
        { range: { 'rule.level': { gte: 7, lt: 12 } } },
      ],
    },
  };
  const authQuery = {
    bool: {
      filter: [{ range: { timestamp: { gte: 'now-24h' } } }],
      should: [
        { terms: { 'rule.groups': ['authentication', 'authentication_failed', 'authentication_success', 'sshd', 'pam'] } },
        {
          query_string: {
            query: 'authentication OR auth OR sshd OR pam OR logon',
            fields: ['rule.description'],
          },
        },
      ],
      minimum_should_match: 1,
    },
  };
  const vulnQuery = {
    bool: {
      filter: [
        { range: { timestamp: { gte: 'now-7d' } } },
        { term: { 'rule.groups': 'vulnerability-detector' } },
      ],
    },
  };
  const scaQuery = {
    bool: {
      filter: [
        { range: { timestamp: { gte: 'now-7d' } } },
        { term: { 'rule.groups': 'sca' } },
      ],
    },
  };
  const fimQuery = {
    bool: {
      filter: [
        { range: { timestamp: { gte: 'now-7d' } } },
        { term: { 'rule.groups': 'syscheck' } },
      ],
    },
  };

  const [indices, latest, last24h, last7d, critical24h, high24h, auth24h, vuln7d, sca7d, fim7d] = await Promise.all([
    indexerGet(`/_cat/indices/${pattern}?format=json&h=index,docs.count,health,status&s=index`),
    indexerPost(`/${pattern}/_search?allow_no_indices=true&ignore_unavailable=true`, aggregationBody),
    countAlerts(pattern, alertWindowQuery),
    countAlerts(pattern, alertWeekQuery),
    countAlerts(pattern, criticalQuery),
    countAlerts(pattern, highQuery),
    countAlerts(pattern, authQuery),
    countAlerts(pattern, vulnQuery),
    countAlerts(pattern, scaQuery),
    countAlerts(pattern, fimQuery),
  ]);

  const track = [
    ['indices', indices],
    ['search', latest],
    ['count24h', last24h],
    ['count7d', last7d],
    ['critical24h', critical24h],
    ['high24h', high24h],
    ['auth24h', auth24h],
    ['vuln7d', vuln7d],
    ['sca7d', sca7d],
    ['fim7d', fim7d],
  ];

  track.forEach(([label, result]) => {
    if (!result.ok) {
      warnings.push(`Indexer ${label} HTTP ${result.status || 0}${result.error ? `: ${truncate(result.error)}` : ''}`);
    }
  });

  const hits = toArray(latest.json?.hits?.hits).map(normalizeAlertHit);
  const latestAlertTimestamp = hits[0] ? hits[0].timestamp : null;
  const freshness = freshnessFromTimestamp(latestAlertTimestamp);
  const indicesSummary = summarizeIndices(indices.json);

  return {
    warnings,
    data: {
      meta: buildMeta('Wazuh Indexer', `POST /${pattern}/_search`, statusFromWarnings(warnings, freshness.status), warnings),
      counts: {
        last24h: asNumber(last24h.json?.count),
        last7d: asNumber(last7d.json?.count),
        critical24h: asNumber(critical24h.json?.count),
        high24h: asNumber(high24h.json?.count),
        authentication24h: auth24h.ok ? asNumber(auth24h.json?.count) : null,
      },
      severityDistribution: extractTerms(latest.json?.aggregations?.severity_distribution).map((item) => ({
        level: item.key,
        count: item.count,
      })),
      topRuleGroups: extractTerms(latest.json?.aggregations?.top_rule_groups),
      topAgentsByAlerts: extractTerms(latest.json?.aggregations?.top_agents),
      latest: hits,
      pipeline: {
        meta: buildMeta('Wazuh Indexer', `GET /_cat/indices/${pattern}`, statusFromWarnings(warnings, freshness.status), warnings),
        alertIndices: {
          pattern,
          present: indicesSummary.count > 0,
          count: indicesSummary.count,
          totalDocuments: indicesSummary.totalDocuments,
          names: indicesSummary.names,
        },
        latestAlertTimestamp,
        ingestionFreshness: freshness,
      },
      heatMap: {
        meta: buildMeta('Wazuh Indexer', `POST /${pattern}/_search hourly_activity`, latest.ok ? freshness.status : 'partial', warnings),
        hourly: extractBuckets(latest.json?.aggregations?.hourly_activity),
        geoAvailable: false,
        note: 'Geo map remains disabled until GeoIP enrichment exists in Wazuh events.',
      },
      coverage: {
        vulnerabilityDetection7d: vuln7d.ok ? asNumber(vuln7d.json?.count) : null,
        sca7d: sca7d.ok ? asNumber(sca7d.json?.count) : null,
        fim7d: fim7d.ok ? asNumber(fim7d.json?.count) : null,
      },
    },
  };
}

async function getAgentDataset() {
  const warnings = [];
  const [list, summary] = await Promise.all([
    wazuhGet('/agents?limit=100&sort=-lastKeepAlive'),
    wazuhGet('/agents/summary/status'),
  ]);

  if (!list.ok) {
    warnings.push(`Agents list HTTP ${list.status || 0}${list.error ? `: ${truncate(list.error)}` : ''}`);
  }
  if (!summary.ok) {
    warnings.push(`Agents summary HTTP ${summary.status || 0}${summary.error ? `: ${truncate(summary.error)}` : ''}`);
  }

  const items = extractAgentItems(list.json).map((agent) => ({
    id: agent.id || null,
    name: agent.name || null,
    ip: agent.ip || null,
    status: agent.status || null,
    version: agent.version || null,
    os: agent.os?.name || agent.os_name || null,
    group: toArray(agent.group || agent.groups).join(', ') || null,
    lastKeepAlive: isoOrNull(agent.lastKeepAlive),
    dateAdd: isoOrNull(agent.dateAdd),
  }));

  const extracted = extractAgentSummary(summary.json, items);
  const liveCount = extracted.total || items.length;

  return {
    warnings,
    data: {
      meta: buildMeta('Wazuh Manager API', 'GET /agents + GET /agents/summary/status', statusFromWarnings(warnings, liveCount ? 'live' : 'empty'), warnings),
      summary: {
        total: liveCount,
        active: extracted.active,
        disconnected: extracted.disconnected,
        neverConnected: extracted.neverConnected,
      },
      topRecentAgents: items.slice(0, 12),
      statuses: [
        { key: 'active', count: extracted.active },
        { key: 'disconnected', count: extracted.disconnected },
        { key: 'never_connected', count: extracted.neverConnected },
      ],
    },
  };
}

async function buildOverview() {
  const [health, alerts, agents] = await Promise.all([
    getHealthDataset(),
    getAlertDataset(),
    getAgentDataset(),
  ]);

  const warnings = [...health.warnings, ...alerts.warnings, ...agents.warnings];
  const affectedAgents = alerts.data.topAgentsByAlerts.length;
  const modules = alerts.data.coverage;
  const freshness = alerts.data.pipeline.ingestionFreshness;

  return responseEnvelope({
    health: health.data,
    alerts: alerts.data,
    agents: agents.data,
    soc: {
      meta: buildMeta('Wazuh Indexer + Wazuh Manager API', 'Derived from /overview aggregation set', statusFromWarnings(warnings, freshness.status), warnings),
      kpis: {
        critical24h: alerts.data.counts.critical24h,
        high24h: alerts.data.counts.high24h,
        authentication24h: alerts.data.counts.authentication24h,
        affectedAgents,
        vulnerabilityAvailable: modules.vulnerabilityDetection7d !== null ? modules.vulnerabilityDetection7d > 0 : null,
        scaAvailable: modules.sca7d !== null ? modules.sca7d > 0 : null,
        fimAvailable: modules.fim7d !== null ? modules.fim7d > 0 : null,
      },
      warnings,
    },
    links: {
      wazuhDashboard: WAZUH_DASHBOARD_URL,
      grafana: GRAFANA_URL,
      existingUi: EXISTING_UI_URL,
    },
  }, warnings);
}

async function buildHealth() {
  const health = await getHealthDataset();
  return responseEnvelope({
    service: health.data.service,
    checks: health.data.checks,
    links: {
      wazuhDashboard: WAZUH_DASHBOARD_URL,
      grafana: GRAFANA_URL,
      existingUi: EXISTING_UI_URL,
    },
  }, health.warnings);
}

async function buildAlerts() {
  const alerts = await getAlertDataset();
  return responseEnvelope({
    alerts: alerts.data,
    links: {
      wazuhDashboard: WAZUH_DASHBOARD_URL,
      grafana: GRAFANA_URL,
    },
  }, alerts.warnings, ['wazuh-indexer']);
}

async function buildAgents() {
  const agents = await getAgentDataset();
  return responseEnvelope({
    agents: agents.data,
    links: {
      wazuhDashboard: WAZUH_DASHBOARD_URL,
    },
  }, agents.warnings, ['wazuh-manager-api']);
}

async function handle(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'no-store');

  try {
    if (req.url === '/health' || req.url === '/wazuh-live-api/health') {
      res.end(JSON.stringify(await buildHealth()));
      return;
    }

    if (req.url === '/overview' || req.url === '/wazuh-live-api/overview') {
      res.end(JSON.stringify(await buildOverview()));
      return;
    }

    if (req.url === '/alerts' || req.url === '/wazuh-live-api/alerts') {
      res.end(JSON.stringify(await buildAlerts()));
      return;
    }

    if (req.url === '/agents' || req.url === '/wazuh-live-api/agents') {
      res.end(JSON.stringify(await buildAgents()));
      return;
    }

    res.statusCode = 404;
    res.end(JSON.stringify(errorEnvelope(404, 'Route not found')));
  } catch (error) {
    res.statusCode = 500;
    res.end(JSON.stringify(errorEnvelope(500, safeError(error), [truncate(error)])));
  }
}

http.createServer(handle).listen(PORT, '0.0.0.0', () => {
  console.log(`wazuh-live-api listening on ${PORT}`);
});
