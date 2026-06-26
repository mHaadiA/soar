const express = require('express');
const axios = require('axios');
const https = require('https');
const net = require('net');
const fs = require('fs');
const crypto = require('crypto');

const db = require('../config/database');
const redis = require('../config/redis');
const logger = require('../utils/logger');

const router = express.Router();

const wazuhAgent = new https.Agent({
  rejectUnauthorized: String(process.env.WAZUH_API_VERIFY_SSL || process.env.WAZUH_API_VERIFY_TLS || 'false') === 'true'
});

const insecureAgent = new https.Agent({ rejectUnauthorized: false });
let wazuhToken = null;
let wazuhTokenUntil = 0;
let wazuhAuthInFlight = null;

function generatedAt() {
  return new Date().toISOString();
}

function buildFreshness(latestEventAt, warnings = []) {
  if (!latestEventAt) {
    return {
      state: 'awaiting_data',
      status: 'empty',
      latest_event_at: null,
      lastEventAt: null,
      age_seconds: null,
      warnings
    };
  }

  const latest = new Date(latestEventAt);
  const ageSeconds = Number.isNaN(latest.getTime()) ? null : Math.max(0, Math.round((Date.now() - latest.getTime()) / 1000));
  const state = ageSeconds == null ? 'unknown' : ageSeconds <= 15 * 60 ? 'fresh' : 'stale';
  return {
    state,
    status: state,
    latest_event_at: Number.isNaN(latest.getTime()) ? null : latest.toISOString(),
    lastEventAt: Number.isNaN(latest.getTime()) ? null : latest.toISOString(),
    age_seconds: ageSeconds,
    warnings
  };
}

function envelope(data, options = {}) {
  const warnings = Array.isArray(options.warnings) ? options.warnings.filter(Boolean) : [];
  const freshness = options.freshness || buildFreshness(null, warnings);
  const generated = generatedAt();
  return {
    success: options.success !== false,
    status: options.status || (warnings.length ? 'degraded' : 'ok'),
    generated_at: generated,
    generatedAt: generated,
    freshness,
    dataFreshness: options.dataFreshness || {
      lastEventSeen: freshness.latest_event_at || null,
      eventFreshnessMinutes: typeof freshness.age_seconds === 'number' ? Math.round(freshness.age_seconds / 60) : null
    },
    data_sources: options.data_sources || options.dataSources || [],
    sourceViews: options.sourceViews || options.data_sources || options.dataSources || [],
    warnings,
    data
  };
}

function send(res, statusCode, data, options = {}) {
  return res.status(statusCode).json(envelope(data, options));
}

function publicEndpoint(name, fallback) {
  return process.env[name] || fallback;
}

function safeMessage(error) {
  if (!error) return 'Unknown error';
  if (error.response) return `HTTP ${error.response.status}`;
  if (error.code) return error.code;
  return error.message || 'Unknown error';
}

async function safeDb(label, fn, warnings, sources) {
  try {
    const value = await fn();
    sources.push(label);
    return value;
  } catch (error) {
    warnings.push(`${label} unavailable: ${safeMessage(error)}`);
    return null;
  }
}

async function tableExists(table) {
  try {
    return await db.schema.hasTable(table);
  } catch {
    return false;
  }
}

async function listTable(table, limit = 250, orderBy = 'updated_at') {
  if (!(await tableExists(table))) return [];
  try {
    return await db(table).select('*').orderBy(orderBy, 'desc').limit(limit);
  } catch {
    return await db(table).select('*').limit(limit);
  }
}

async function countTable(table, whereBuilder) {
  if (!(await tableExists(table))) return null;
  const query = db(table).count('* as count').first();
  if (whereBuilder) whereBuilder(query);
  const row = await query;
  return Number(row?.count || 0);
}

async function httpProbe({ id, name, type, vendor, endpoint, container, method = 'GET', auth, timeout = 5000, httpsAgent, healthyStatuses, headers }) {
  const started = Date.now();
  try {
    const response = await axios({
      method,
      url: endpoint,
      timeout,
      auth,
      headers,
      proxy: false,
      httpsAgent: endpoint.startsWith('https:') ? (httpsAgent || insecureAgent) : undefined,
      validateStatus: () => true
    });
    const latency = Date.now() - started;
    const reachable = response.status >= 200 && response.status < 500;
    const healthy = Array.isArray(healthyStatuses)
      ? healthyStatuses.includes(response.status)
      : response.status >= 200 && response.status < 300;
    return {
      id,
      name,
      type,
      vendor,
      endpoint,
      container,
      status: reachable ? 'reachable' : 'unreachable',
      health: healthy ? 'healthy' : 'degraded',
      latency_ms: latency,
      last_checked: generatedAt(),
      records: null,
      warning: healthy ? null : `Endpoint returned HTTP ${response.status}`
    };
  } catch (error) {
    return {
      id,
      name,
      type,
      vendor,
      endpoint,
      container,
      status: 'unreachable',
      health: 'error',
      latency_ms: Date.now() - started,
      last_checked: generatedAt(),
      records: null,
      warning: safeMessage(error)
    };
  }
}

async function tcpProbe({ id, name, type, vendor, host, port, endpoint, container, timeout = 4000 }) {
  const started = Date.now();
  return new Promise((resolve) => {
    const socket = net.createConnection({ host, port });
    let done = false;
    const finish = (status, health, warning = null) => {
      if (done) return;
      done = true;
      socket.destroy();
      resolve({
        id,
        name,
        type,
        vendor,
        endpoint: endpoint || `${host}:${port}`,
        container,
        status,
        health,
        latency_ms: Date.now() - started,
        last_checked: generatedAt(),
        records: null,
        warning
      });
    };
    socket.setTimeout(timeout);
    socket.on('connect', () => finish('reachable', 'healthy'));
    socket.on('timeout', () => finish('unreachable', 'error', 'Connection timed out'));
    socket.on('error', (error) => finish('unreachable', 'error', safeMessage(error)));
  });
}

function wazuhConfig() {
  return {
    url: process.env.WAZUH_API_URL || 'https://cybersoc-wazuh-manager-1:55000',
    user: process.env.WAZUH_API_USER || process.env.WAZUH_API_USERNAME || '',
    password: process.env.WAZUH_API_PASSWORD || '',
    uiUrl: process.env.WAZUH_UI_URL || 'https://127.0.0.1:5601'
  };
}

function indexerConfig() {
  return {
    url: process.env.WAZUH_INDEXER_URL || process.env.INDEXER_URL || 'https://cybersoc-platform-wazuh-indexer-1:9200',
    user: process.env.WAZUH_INDEXER_USER || process.env.INDEXER_USERNAME || '',
    password: process.env.WAZUH_INDEXER_PASSWORD || process.env.INDEXER_PASSWORD || ''
  };
}

async function getWazuhToken() {
  const cfg = wazuhConfig();
  if (!cfg.user || !cfg.password) {
    return { ok: false, warning: 'WAZUH_API_USER or WAZUH_API_PASSWORD is not configured' };
  }
  if (wazuhToken && Date.now() < wazuhTokenUntil) {
    return { ok: true, token: wazuhToken };
  }
  if (wazuhAuthInFlight) {
    return wazuhAuthInFlight;
  }

  wazuhAuthInFlight = (async () => {
    try {
    const response = await axios.get(`${cfg.url}/security/user/authenticate?raw=true`, {
      auth: { username: cfg.user, password: cfg.password },
      httpsAgent: wazuhAgent,
      timeout: 10000,
      proxy: false,
      responseType: 'text',
      validateStatus: () => true
    });
    if (response.status >= 200 && response.status < 300 && response.data) {
      wazuhToken = String(response.data).trim();
      wazuhTokenUntil = Date.now() + 5 * 60 * 1000;
      return { ok: true, token: wazuhToken };
    }
    return { ok: false, warning: `Wazuh authentication failed with HTTP ${response.status}` };
    } catch (error) {
    return { ok: false, warning: `Wazuh authentication failed: ${safeMessage(error)}` };
    } finally {
      wazuhAuthInFlight = null;
    }
  })();

  return wazuhAuthInFlight;
}

async function wazuhRequest(path) {
  const auth = await getWazuhToken();
  if (!auth.ok) return { ok: false, warning: auth.warning, data: null, status: 0 };
  try {
    const response = await axios.get(`${wazuhConfig().url}${path}`, {
      headers: { Authorization: `Bearer ${auth.token}` },
      httpsAgent: wazuhAgent,
      timeout: 15000,
      proxy: false,
      validateStatus: () => true
    });
    return {
      ok: response.status >= 200 && response.status < 300,
      status: response.status,
      data: response.data,
      warning: response.status >= 400 ? `Wazuh API ${path} returned HTTP ${response.status}` : null
    };
  } catch (error) {
    return { ok: false, status: 0, data: null, warning: `Wazuh API ${path} unavailable: ${safeMessage(error)}` };
  }
}

async function indexerRequest(path, body) {
  const cfg = indexerConfig();
  if (!cfg.user || !cfg.password) {
    return { ok: false, warning: 'WAZUH_INDEXER_USER or WAZUH_INDEXER_PASSWORD is not configured', data: null };
  }
  try {
    const response = await axios({
      method: body ? 'POST' : 'GET',
      url: `${cfg.url}${path}`,
      data: body,
      auth: { username: cfg.user, password: cfg.password },
      httpsAgent: insecureAgent,
      timeout: 15000,
      proxy: false,
      validateStatus: () => true
    });
    return {
      ok: response.status >= 200 && response.status < 300,
      status: response.status,
      data: response.data,
      warning: response.status >= 400 ? `Wazuh Indexer ${path} returned HTTP ${response.status}` : null
    };
  } catch (error) {
    return { ok: false, data: null, warning: `Wazuh Indexer ${path} unavailable: ${safeMessage(error)}` };
  }
}

function itemsFromWazuh(result) {
  return result?.data?.data?.affected_items || [];
}

function totalFromIndexer(result) {
  const total = result?.data?.hits?.total;
  return typeof total === 'number' ? total : Number(total?.value || 0);
}

async function searchWazuhAlerts(query = {}, size = 100) {
  return indexerRequest('/wazuh-alerts-*/_search', {
    size,
    sort: [{ timestamp: { order: 'desc', unmapped_type: 'date' } }],
    query: Object.keys(query).length ? query : { match_all: {} }
  });
}

function normalizeAgent(agent) {
  return {
    wazuh_agent_id: agent.id || null,
    hostname: agent.name || null,
    ip: agent.ip || null,
    os: agent.os?.name || agent.os?.platform || null,
    platform: agent.os?.platform || null,
    version: agent.version || null,
    group: Array.isArray(agent.group) ? agent.group.join(', ') : agent.group || null,
    status: agent.status || 'unknown',
    last_keepalive: agent.lastKeepAlive || agent.last_keepalive || null
  };
}

function severityFromRuleLevel(level) {
  const n = Number(level || 0);
  if (n >= 12) return 'critical';
  if (n >= 7) return 'high';
  if (n >= 4) return 'medium';
  return 'low';
}

function normalizeSeverity(value, fallback = 'medium') {
  const normalized = String(value || '').toLowerCase();
  return ['critical', 'high', 'medium', 'low'].includes(normalized) ? normalized : fallback;
}

function normalizeStatus(value) {
  const normalized = String(value || '').toLowerCase();
  if (['investigating', 'triaged', 'closed', 'open'].includes(normalized)) return normalized;
  if (['resolved', 'acknowledged'].includes(normalized)) return normalized === 'resolved' ? 'closed' : 'triaged';
  if (['active'].includes(normalized)) return 'open';
  return 'open';
}

function eventTimestamp(row) {
  return row?.timestamp || row?.['@timestamp'] || row?.created_at || row?.last_seen || row?.first_seen || null;
}

function mitreFromAlert(row) {
  const mitre = row?.rule?.mitre;
  const ids = Array.isArray(mitre?.id) ? mitre.id : row?.mitre_technique ? [row.mitre_technique] : Array.isArray(row?.mitre_attack) ? row.mitre_attack : [];
  const tactics = Array.isArray(mitre?.tactic) ? mitre.tactic : row?.mitre_tactic ? [row.mitre_tactic] : [];
  return ids.map((id, index) => ({ id, tactic: tactics[index] || tactics[0] || null }));
}

function normalizeWazuhAlert(row) {
  const timestamp = eventTimestamp(row);
  return {
    id: `wazuh-${row.id || crypto.createHash('sha1').update(JSON.stringify(row).slice(0, 1000)).digest('hex')}`,
    title: row?.rule?.description || row?.decoder?.name || 'Wazuh alert',
    severity: severityFromRuleLevel(row?.rule?.level),
    status: 'open',
    source: 'wazuh',
    source_product: row?.decoder?.name || row?.input?.type || 'wazuh-indexer',
    rule_id: row?.rule?.id || null,
    rule_level: row?.rule?.level ?? null,
    timestamp,
    createdAt: timestamp,
    asset: row?.agent?.name || row?.location || null,
    src_ip: row?.data?.srcip || row?.data?.src_ip || row?.src_ip || null,
    dst_ip: row?.data?.dstip || row?.data?.dst_ip || row?.dst_ip || null,
    mitre: mitreFromAlert(row),
    description: row?.full_log || row?.rule?.description || 'Wazuh alert from live indexer',
    raw: row,
    safeActions: workflowActions(true)
  };
}

function normalizeWazuhAlertType(row) {
  const groups = Array.isArray(row?.rule?.groups) ? row.rule.groups.map((item) => String(item).toLowerCase()) : [];
  if (groups.some((item) => item.includes('sca'))) return 'wazuh_sca';
  if (groups.some((item) => item.includes('fim') || item.includes('syscheck'))) return 'wazuh_fim';
  if (groups.some((item) => item.includes('vulnerability'))) return 'wazuh_vulnerability';
  if (groups.some((item) => item.includes('authentication') || item.includes('windows'))) return 'wazuh_identity';
  return 'wazuh_alert';
}

function scoreWazuhParserQuality(row) {
  const checks = [
    eventTimestamp(row),
    row?.rule?.id,
    row?.rule?.level !== undefined && row?.rule?.level !== null,
    row?.agent?.name || row?.location,
    row?.decoder?.name || row?.input?.type,
    row?.data?.srcip || row?.data?.src_ip || row?.src_ip || row?.data?.dstip || row?.data?.dst_ip || row?.dst_ip,
    row?.full_log || row?.rule?.description,
    row?.rule?.groups || row?.rule?.mitre,
    row?.data,
    row?.manager?.name || row?.cluster?.name || row?.index
  ];
  return Math.round((checks.filter(Boolean).length / checks.length) * 100);
}

function wazuhAlertToThreatEvent(row) {
  const timestamp = eventTimestamp(row);
  const parsedTimestamp = timestamp ? new Date(timestamp) : null;
  if (!parsedTimestamp || Number.isNaN(parsedTimestamp.getTime())) return null;

  const srcIp = row?.data?.srcip || row?.data?.src_ip || row?.src_ip || null;
  const dstIp = row?.data?.dstip || row?.data?.dst_ip || row?.dst_ip || null;
  const idMaterial = `${row.index || row._index || 'wazuh-alerts'}:${row.id || row._id || JSON.stringify(row).slice(0, 1000)}`;
  const digest = crypto.createHash('sha1').update(idMaterial).digest('hex');
  const severity = severityFromRuleLevel(row?.rule?.level);
  const sourceProduct = row?.decoder?.name || row?.input?.type || 'wazuh-indexer';
  const description = row?.full_log || row?.rule?.description || 'Wazuh alert from live indexer';
  const parsedFields = {
    has_rule: Boolean(row?.rule?.id),
    has_agent: Boolean(row?.agent?.name),
    has_src_ip: Boolean(srcIp),
    has_dst_ip: Boolean(dstIp),
    has_mitre: Boolean(row?.rule?.mitre),
    groups: row?.rule?.groups || []
  };

  return {
    id: `wazuh-threat-${digest}`,
    external_id: row.id || row._id || null,
    integration_id: 'wazuh-indexer',
    asset_id: null,
    timestamp: parsedTimestamp,
    severity,
    type: row?.rule?.description || row?.decoder?.name || 'Wazuh alert',
    source: srcIp || row?.agent?.name || row?.location || sourceProduct,
    destination: dstIp || row?.agent?.name || 'cybersoc',
    description: String(description).slice(0, 4000),
    status: 'active',
    indicators: JSON.stringify([srcIp, dstIp, row?.data?.url, row?.data?.domain, row?.data?.hash].filter(Boolean)),
    raw_data: JSON.stringify({ index: row.index || row._index || null, id: row.id || row._id || null, alert: row }),
    normalized_severity: severity,
    normalized_type: normalizeWazuhAlertType(row),
    parser_name: 'wazuh-indexer-alerts',
    parser_quality: scoreWazuhParserQuality(row),
    vendor: 'wazuh',
    product: sourceProduct,
    device_name: row?.agent?.name || row?.manager?.name || null,
    event_action: row?.rule?.description || null,
    src_ip: srcIp,
    dst_ip: dstIp,
    normalized_source_type: 'wazuh-indexer',
    parser_version: 'v1',
    parsed_fields: JSON.stringify(parsedFields),
    updated_at: new Date()
  };
}

async function syncWazuhAlertsToThreatEvents(limit = 500) {
  if (!(await tableExists('threat_events'))) {
    return { inserted: 0, updated: 0, skipped: 0, warnings: ['threat_events table is not available'], sources: [] };
  }

  const cappedLimit = Math.max(1, Math.min(Number(limit || 500), 1000));
  const result = await searchWazuhAlerts({ range: { timestamp: { gte: 'now-24h' } } }, cappedLimit);
  const warnings = [result.warning].filter(Boolean);
  if (!result.ok) {
    return { inserted: 0, updated: 0, skipped: 0, warnings, sources: [] };
  }

  const hits = result.data?.hits?.hits || [];
  let inserted = 0;
  let updated = 0;
  let skipped = 0;

  for (const hit of hits) {
    const row = wazuhAlertToThreatEvent({ id: hit._id, index: hit._index, ...hit._source });
    if (!row) {
      skipped += 1;
      continue;
    }
    const existing = await db('threat_events').where({ id: row.id }).first();
    if (existing) {
      await db('threat_events').where({ id: row.id }).update(row);
      updated += 1;
    } else {
      await db('threat_events').insert({ ...row, created_at: new Date() });
      inserted += 1;
    }
  }

  const latestRow = await db('threat_events').max({ latest_event_at: 'timestamp' }).first();

  return {
    inserted,
    updated,
    skipped,
    total_seen: hits.length,
    latest_event_at: latestRow?.latest_event_at || null,
    warnings,
    sources: ['wazuh-indexer.wazuh-alerts-*', 'postgres.threat_events']
  };
}

function normalizeDbAlert(row) {
  const timestamp = eventTimestamp(row);
  return {
    id: row.id,
    title: row.title || 'Persisted alert',
    severity: normalizeSeverity(row.severity),
    status: normalizeStatus(row.status),
    source: row.origin || row.source || 'postgres',
    source_product: row.source_product || row.origin || 'postgres.alerts',
    rule_id: row.rule_id || null,
    rule_level: null,
    timestamp,
    createdAt: timestamp,
    asset: row.asset_key || null,
    src_ip: row.src_ip || null,
    dst_ip: row.dst_ip || null,
    mitre: mitreFromAlert(row),
    description: row.description || '',
    incidentId: row.incident_id || null,
    incidentNumber: row.incident_number || null,
    owner: row.owner || null,
    raw: row,
    safeActions: workflowActions(true)
  };
}

function workflowActions(enabled) {
  return {
    triage: { enabled, reason: enabled ? null : 'Alert workflow is unavailable' },
    assignOwner: { enabled, reason: enabled ? null : 'Alert workflow is unavailable' },
    markInvestigating: { enabled, reason: enabled ? null : 'Alert workflow is unavailable' },
    createIncident: { enabled, reason: enabled ? null : 'Local incident workflow is available' },
    suppressRequest: { enabled, reason: enabled ? null : 'Alert workflow is unavailable' },
    closeRequest: { enabled, reason: enabled ? null : 'Alert workflow is unavailable' }
  };
}

async function loadNormalizedAlerts(limit = 250) {
  const warnings = [];
  const sources = [];
  const wazuhResult = await searchWazuhAlerts({ range: { timestamp: { gte: 'now-24h' } } }, Math.min(limit, 500));
  if (wazuhResult.warning) warnings.push(wazuhResult.warning);
  const wazuhAlerts = wazuhResult.ok
    ? (wazuhResult.data?.hits?.hits || []).map((hit) => normalizeWazuhAlert({ id: hit._id, index: hit._index, ...hit._source }))
    : [];
  if (wazuhResult.ok) sources.push('wazuh-indexer.wazuh-alerts-*');

  const dbAlerts = await safeDb('postgres.alerts', async () => {
    if (!(await tableExists('alerts'))) return [];
    const rows = await db('alerts').select('*').orderBy('created_at', 'desc').limit(limit);
    return rows.map(normalizeDbAlert);
  }, warnings, sources) || [];

  const byId = new Map();
  [...wazuhAlerts, ...dbAlerts].forEach((alert) => {
    if (!byId.has(alert.id)) byId.set(alert.id, alert);
  });
  const alerts = Array.from(byId.values()).sort((a, b) => new Date(b.timestamp || 0).getTime() - new Date(a.timestamp || 0).getTime());
  const alertIds = alerts.map((alert) => alert.id).filter(Boolean);
  if (alertIds.length && await tableExists('incidents')) {
    const incidentLinks = await safeDb('postgres.incidents.alert_links', async () =>
      db('incidents')
        .select('id', 'incident_number', 'source_id', 'alert_id', 'status')
        .whereIn('source_id', alertIds)
        .orWhereIn('alert_id', alertIds),
    warnings, sources) || [];
    const byAlert = new Map();
    incidentLinks.forEach((incident) => {
      if (incident.source_id) byAlert.set(incident.source_id, incident);
      if (incident.alert_id) byAlert.set(incident.alert_id, incident);
    });
    alerts.forEach((alert) => {
      const incident = byAlert.get(alert.id);
      if (incident) {
        alert.incidentId = incident.id;
        alert.incidentNumber = incident.incident_number;
        alert.workflow_status = incident.status;
      }
    });
  }
  const latestEventAt = alerts[0]?.timestamp || null;
  return {
    alerts,
    total: wazuhResult.ok ? totalFromIndexer(wazuhResult) + dbAlerts.length : alerts.length,
    warnings,
    sources,
    freshness: buildFreshness(latestEventAt, warnings)
  };
}

function isPrivateIp(ip) {
  if (!ip || typeof ip !== 'string') return false;
  const parts = ip.split('.').map(Number);
  if (parts.length !== 4 || parts.some((part) => Number.isNaN(part))) return false;
  if (parts[0] === 10 || parts[0] === 127) return true;
  if (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31) return true;
  if (parts[0] === 192 && parts[1] === 168) return true;
  if (parts[0] === 169 && parts[1] === 254) return true;
  return false;
}

function extractIps(text) {
  if (!text) return [];
  const matches = String(text).match(/\b(?:\d{1,3}\.){3}\d{1,3}\b/g) || [];
  return Array.from(new Set(matches)).filter((ip) => ip.split('.').every((part) => Number(part) >= 0 && Number(part) <= 255));
}

async function geoStatus() {
  const configuredPath = process.env.GEOIP_MMDB || null;
  const standardPaths = ['/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb', '/usr/share/GeoIP/GeoLite2-City.mmdb'];
  const candidates = [configuredPath, ...standardPaths].filter(Boolean);
  const availablePath = candidates.find((candidate) => fs.existsSync(candidate)) || null;
  let geoip2Installed = false;
  try {
    require.resolve('geoip2');
    geoip2Installed = true;
  } catch {
    geoip2Installed = false;
  }
  return {
    configured: Boolean(availablePath && geoip2Installed),
    mmdb_path: availablePath,
    geoip2_installed: geoip2Installed,
    private_ip_handling: 'private IPs are labelled internal and are not geolocation failures',
    standard_paths: standardPaths
  };
}

async function ensureWorkflowTables() {
  if (!(await tableExists('soc_investigations'))) {
    await db.schema.createTable('soc_investigations', (table) => {
      table.text('id').primary();
      table.text('alert_id').notNullable();
      table.text('status').notNullable().defaultTo('investigating');
      table.text('owner');
      table.jsonb('alert_snapshot').notNullable().defaultTo(db.raw("'{}'::jsonb"));
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(db.fn.now());
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(db.fn.now());
    });
  }
  if (!(await tableExists('soc_action_audit'))) {
    await db.schema.createTable('soc_action_audit', (table) => {
      table.text('id').primary();
      table.text('action').notNullable();
      table.text('alert_id');
      table.text('actor');
      table.jsonb('details').notNullable().defaultTo(db.raw("'{}'::jsonb"));
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(db.fn.now());
    });
  }
}

async function auditAction(action, alertId, actor, details) {
  await ensureWorkflowTables();
  await db('soc_action_audit').insert({
    id: `audit-${Date.now()}-${crypto.randomBytes(4).toString('hex')}`,
    action,
    alert_id: alertId,
    actor: actor || 'localhost-bootstrap',
    details: JSON.stringify(details || {}),
    created_at: new Date()
  });
}

function summarizeAlerts(alerts) {
  const severity = { critical: 0, high: 0, medium: 0, low: 0 };
  const sources = {};
  let oldestOpenAt = null;

  alerts.forEach((alert) => {
    const sev = normalizeSeverity(alert.severity, 'medium');
    severity[sev] = (severity[sev] || 0) + 1;
    const source = alert.source || 'unknown';
    sources[source] = (sources[source] || 0) + 1;
    if (normalizeStatus(alert.status) !== 'closed' && alert.timestamp) {
      const ts = new Date(alert.timestamp);
      if (!Number.isNaN(ts.getTime()) && (!oldestOpenAt || ts < oldestOpenAt)) oldestOpenAt = ts;
    }
  });

  return {
    severity,
    source_counts: sources,
    queue_age_seconds: oldestOpenAt ? Math.max(0, Math.round((Date.now() - oldestOpenAt.getTime()) / 1000)) : null
  };
}

async function findNormalizedAlert(alertId) {
  const result = await loadNormalizedAlerts(500);
  const decoded = decodeURIComponent(alertId);
  const alert = result.alerts.find((item) =>
    item.id === alertId ||
    item.id === decoded ||
    String(item.id).replace(/^wazuh-/, '') === decoded
  );
  return { ...result, alert };
}

function incidentPriority(severity) {
  return { critical: 'P1', high: 'P2', medium: 'P3', low: 'P4' }[normalizeSeverity(severity, 'medium')];
}

async function createOrLinkIncidentFromAlert(alert, actor) {
  if (!(await tableExists('incidents'))) {
    throw new Error('PostgreSQL incidents table is not available');
  }

  const existing = await db('incidents')
    .where({ source_type: 'correlated_alert', source_id: alert.id })
    .first();
  if (existing) {
    await auditAction('alert_incident_linked', alert.id, actor, { incident_id: existing.id, incident_number: existing.incident_number });
    return { incident: existing, created: false };
  }

  const now = new Date();
  const digest = crypto.createHash('sha1').update(String(alert.id)).digest('hex').slice(0, 10);
  const incidentNumber = `INC-${now.toISOString().slice(0, 10).replace(/-/g, '')}-${digest.slice(0, 6).toUpperCase()}`;
  const tags = ['soc-workflow', alert.source || 'unknown', alert.rule_id || 'no-rule'].filter(Boolean);
  const context = {
    alert_id: alert.id,
    source: alert.source,
    source_product: alert.source_product,
    rule_id: alert.rule_id,
    rule_level: alert.rule_level,
    mitre: alert.mitre || [],
    asset: alert.asset || null,
    src_ip: alert.src_ip || null,
    dst_ip: alert.dst_ip || null,
    priority: incidentPriority(alert.severity),
    alert_snapshot: alert
  };
  const statusHistory = [{
    id: `status-${Date.now()}-created`,
    status: 'open',
    label: 'open',
    timestamp: now.toISOString(),
    actor: actor || 'localhost-bootstrap',
    note: 'Incident created from normalized live alert evidence'
  }];
  const [incident] = await db('incidents')
    .insert({
      id: `incident-${digest}`,
      incident_number: incidentNumber,
      title: alert.title || 'Security alert investigation',
      description: alert.description || 'Incident created from a live normalized alert.',
      severity: normalizeSeverity(alert.severity, 'medium'),
      status: 'open',
      source_type: 'correlated_alert',
      source_id: alert.id,
      owner: actor || null,
      assigned_to: null,
      tags: JSON.stringify(tags),
      context: JSON.stringify(context),
      notes: JSON.stringify([]),
      status_history: JSON.stringify(statusHistory),
      alert_id: alert.id,
      rule_id: alert.rule_id || null,
      priority: incidentPriority(alert.severity),
      category: 'security',
      created_from: 'alert_promotion',
      created_at: now,
      updated_at: now,
      closed_at: null
    })
    .returning('*');

  await auditAction('alert_incident_created', alert.id, actor, { incident_id: incident.id, incident_number: incident.incident_number });
  return { incident, created: true };
}

async function loadAssetsWithWazuh() {
  const warnings = [];
  const sources = [];
  const assets = await safeDb('postgres.assets', () => listTable('assets', 500, 'updated_at'), warnings, sources) || [];
  const agentsResult = await wazuhRequest('/agents?limit=500');
  if (agentsResult.warning) warnings.push(agentsResult.warning);
  if (agentsResult.ok) sources.push('wazuh-manager.agents');
  const agents = itemsFromWazuh(agentsResult).map(normalizeAgent);

  const byIp = new Map(agents.filter((agent) => agent.ip).map((agent) => [agent.ip, agent]));
  const byName = new Map(agents.filter((agent) => agent.hostname).map((agent) => [String(agent.hostname).toLowerCase(), agent]));
  const merged = assets.map((asset) => {
    const agent = byIp.get(asset.ip) || byName.get(String(asset.name || '').toLowerCase()) || null;
    return {
      id: asset.id,
      name: asset.name,
      hostname: asset.name,
      ip: asset.ip,
      os: asset.os || agent?.os || null,
      platform: agent?.platform || null,
      type: asset.type,
      owner: asset.owner,
      criticality: asset.criticality,
      status: asset.status || 'unknown',
      last_seen: asset.last_seen || null,
      risk_score: asset.risk_score ?? null,
      vulnerabilities: asset.vulnerabilities ?? null,
      wazuh_agent_status: agent?.status || 'never_enrolled',
      wazuh_agent_id: agent?.wazuh_agent_id || null,
      last_keepalive: agent?.last_keepalive || null,
      group: agent?.group || null,
      enrollment_status: agent ? 'enrolled' : 'never_enrolled'
    };
  });

  const knownAssetKeys = new Set(merged.flatMap((asset) => [asset.ip, String(asset.hostname || '').toLowerCase()]).filter(Boolean));
  agents.forEach((agent) => {
    if (knownAssetKeys.has(agent.ip) || knownAssetKeys.has(String(agent.hostname || '').toLowerCase())) return;
    merged.push({
      id: `wazuh-agent-${agent.wazuh_agent_id}`,
      name: agent.hostname || `Wazuh Agent ${agent.wazuh_agent_id}`,
      hostname: agent.hostname,
      ip: agent.ip,
      os: agent.os,
      platform: agent.platform,
      type: 'endpoint',
      owner: null,
      criticality: null,
      status: agent.status === 'active' ? 'online' : 'offline',
      last_seen: agent.last_keepalive,
      risk_score: null,
      vulnerabilities: null,
      wazuh_agent_status: agent.status,
      wazuh_agent_id: agent.wazuh_agent_id,
      last_keepalive: agent.last_keepalive,
      group: agent.group,
      enrollment_status: 'enrolled'
    });
  });

  return { assets: merged, warnings, sources };
}

function isLocal(req) {
  const ip = req.ip || req.socket?.remoteAddress || '';
  return ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(ip) || ip.startsWith('::ffff:172.') || ip.startsWith('172.');
}

function requireAdminOrLocal(req, res, next) {
  if (isLocal(req)) return next();
  if (req.user?.role === 'admin') return next();
  return send(res, 403, { reason: 'Admin role required outside localhost bootstrap path' }, { status: 'forbidden' });
}

function serviceCatalog() {
  return [
    { id: 'cybersoc-backend', name: 'CyberSOC Backend/API', type: 'api', vendor: 'CyberSOC', endpoint: 'http://backend:3001/health', container: 'cybersoc-platform-backend-1' },
    { id: 'frontend-proxy', name: 'Frontend / Proxy', type: 'frontend', vendor: 'nginx', endpoint: 'http://frontend/healthz', container: 'cybersoc-platform-frontend-1' },
    { id: 'wazuh-manager', name: 'Wazuh Manager', type: 'siem', vendor: 'Wazuh', endpoint: `${wazuhConfig().url}/manager/status`, container: 'cybersoc-wazuh-manager-1', wazuh: true },
    { id: 'wazuh-dashboard', name: 'Wazuh Dashboard', type: 'ui', vendor: 'Wazuh', host: process.env.WAZUH_DASHBOARD_HEALTH_HOST || 'cybersoc-wazuh-dashboard-1', port: Number(process.env.WAZUH_DASHBOARD_HEALTH_PORT || 5601), endpoint: process.env.WAZUH_UI_URL || 'https://127.0.0.1:5601', container: 'cybersoc-wazuh-dashboard-1' },
    { id: 'wazuh-indexer', name: 'Wazuh Indexer', type: 'indexer', vendor: 'Wazuh', endpoint: `${indexerConfig().url}/_cluster/health`, container: 'cybersoc-platform-wazuh-indexer-1', indexer: true },
    { id: 'elasticsearch', name: 'Elasticsearch', type: 'search', vendor: 'Elastic', endpoint: 'http://elasticsearch:9200/_cluster/health', container: 'cybersoc-platform-elasticsearch-1' },
    { id: 'postgresql', name: 'PostgreSQL', type: 'database', vendor: 'PostgreSQL', host: process.env.DB_HOST || 'postgres', port: Number(process.env.DB_PORT || 5432), container: 'cybersoc-platform-postgres-1' },
    { id: 'redis', name: 'Redis', type: 'cache', vendor: 'Redis', host: 'redis', port: 6379, container: 'cybersoc-platform-redis-1' },
    { id: 'rabbitmq', name: 'RabbitMQ', type: 'message-bus', vendor: 'RabbitMQ', endpoint: process.env.RABBITMQ_MANAGEMENT_URL || 'http://172.19.0.1:15672/api/overview', container: 'cybersoc-rabbitmq', auth: process.env.RABBITMQ_USER && process.env.RABBITMQ_PASSWORD ? { username: process.env.RABBITMQ_USER, password: process.env.RABBITMQ_PASSWORD } : undefined },
    { id: 'prometheus', name: 'Prometheus', type: 'metrics', vendor: 'Prometheus', endpoint: process.env.PROMETHEUS_READY_URL || 'http://172.19.0.1:9090/-/ready', container: 'cybersoc-prometheus' },
    { id: 'grafana', name: 'Grafana', type: 'observability', vendor: 'Grafana', endpoint: 'http://grafana:3000/api/health', container: 'cybersoc-platform-grafana-1' },
    { id: 'thehive', name: 'TheHive', type: 'case-management', vendor: 'StrangeBee', endpoint: 'http://thehive:9000/api/status', container: 'cybersoc-thehive-1' },
    { id: 'misp', name: 'MISP', type: 'threat-intel', vendor: 'MISP', endpoint: 'https://misp/users/login', container: 'cybersoc-misp-1', headers: { Accept: 'text/html' } },
    { id: 'cortex', name: 'Cortex', type: 'response', vendor: 'TheHive Project', endpoint: 'http://cortex:9001/api/status', container: 'cybersoc-cortex-1' },
    { id: 'cassandra', name: 'Cassandra', type: 'database', vendor: 'Apache Cassandra', host: 'cassandra', port: 9042, container: 'cybersoc-cassandra-1' },
    { id: 'syslog-ingestion', name: 'Syslog Ingestion', type: 'ingestion', vendor: 'CyberSOC', host: '127.0.0.1', port: Number(process.env.SYSLOG_PORT || 5514), container: 'cybersoc-platform-backend-1' }
  ];
}

async function discoverIntegrations() {
  const checks = await Promise.all(serviceCatalog().map(async (item) => {
    if (item.id === 'cybersoc-backend') {
      const databaseHealthy = await db.checkConnection().catch(() => false);
      return {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: item.vendor,
        endpoint: item.endpoint,
        container: item.container,
        status: 'reachable',
        health: databaseHealthy ? 'healthy' : 'degraded',
        latency_ms: 0,
        last_checked: generatedAt(),
        records: null,
        warning: databaseHealthy ? null : 'Backend is running but PostgreSQL connection check failed'
      };
    }
    if (item.id === 'postgresql') {
      const databaseHealthy = await db.checkConnection().catch(() => false);
      return {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: item.vendor,
        endpoint: item.endpoint || `${item.host}:${item.port}`,
        container: item.container,
        status: databaseHealthy ? 'reachable' : 'unreachable',
        health: databaseHealthy ? 'healthy' : 'error',
        latency_ms: 0,
        last_checked: generatedAt(),
        records: null,
        warning: databaseHealthy ? null : 'PostgreSQL connection check failed'
      };
    }
    if (item.id === 'redis') {
      const redisHealthy = redis.isConnected();
      return {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: item.vendor,
        endpoint: item.endpoint || `${item.host}:${item.port}`,
        container: item.container,
        status: redisHealthy ? 'reachable' : 'unreachable',
        health: redisHealthy ? 'healthy' : 'error',
        latency_ms: 0,
        last_checked: generatedAt(),
        records: null,
        warning: redisHealthy ? null : 'Redis client is not connected'
      };
    }
    if (item.wazuh) {
      const started = Date.now();
      const status = await wazuhRequest('/manager/status');
      const fallback = status.ok ? null : await wazuhRequest('/agents?limit=1');
      const reachable = status.ok || fallback?.ok;
      const warning = status.ok
        ? null
        : (fallback?.ok ? `${status.warning}; fallback Wazuh /agents probe succeeded` : status.warning || fallback?.warning);
      return {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: item.vendor,
        endpoint: wazuhConfig().url,
        dashboard_url: wazuhConfig().uiUrl,
        container: item.container,
        status: reachable ? 'reachable' : 'unreachable',
        health: reachable ? (status.ok ? 'healthy' : 'degraded') : 'error',
        latency_ms: Date.now() - started,
        last_checked: generatedAt(),
        records: null,
        warning
      };
    }
    if (item.indexer) {
      const started = Date.now();
      const status = await indexerRequest('/_cluster/health');
      return {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: item.vendor,
        endpoint: indexerConfig().url,
        container: item.container,
        status: status.ok ? 'reachable' : 'unreachable',
        health: status.data?.status || (status.ok ? 'healthy' : 'error'),
        latency_ms: Date.now() - started,
        last_checked: generatedAt(),
        records: null,
        warning: status.warning
      };
    }
    if (item.host && item.port) return tcpProbe(item);
    return httpProbe(item);
  }));

  const warnings = checks.filter((check) => check.warning).map((check) => `${check.name}: ${check.warning}`);
  return {
    registry: checks,
    summary: {
      total: checks.length,
      connected: checks.filter((check) => check.health === 'healthy' || check.health === 'green').length,
      degraded: checks.filter((check) => check.health === 'degraded' || check.health === 'yellow').length,
      unavailable: checks.filter((check) => check.health === 'error' || check.status === 'unreachable').length
    },
    warnings
  };
}

function normalizeIncidentRow(row = {}) {
  return {
    id: row.id || row.incident_number || null,
    incident_number: row.incident_number || null,
    title: row.title || row.name || 'Untitled incident',
    severity: normalizeSeverity(row.severity || row.priority || 'medium'),
    status: row.status || 'open',
    source_type: row.source_type || row.source || null,
    source_id: row.source_id || row.alert_id || null,
    owner: row.owner || row.assigned_to || null,
    created_at: row.created_at || null,
    updated_at: row.updated_at || null,
    closed_at: row.closed_at || null,
    due_at: row.due_at || null
  };
}

async function loadIncidentsContract(limit = 250) {
  const sources = [];
  if (!(await tableExists('incidents'))) {
    return {
      incidents: [],
      sources,
      warnings: ['PostgreSQL incidents table is not present; local case workflow has no persisted incidents yet']
    };
  }
  try {
    const rows = await listTable('incidents', limit, 'updated_at');
    sources.push('postgres.incidents');
    return {
      incidents: rows.map(normalizeIncidentRow),
      sources,
      warnings: []
    };
  } catch (error) {
    return {
      incidents: [],
      sources,
      warnings: [`postgres.incidents unavailable: ${safeMessage(error)}`]
    };
  }
}

async function loadInvestigationsContract(limit = 250) {
  const sources = [];
  if (!(await tableExists('soc_investigations'))) {
    return {
      investigations: [],
      sources,
      warnings: ['PostgreSQL soc_investigations table is not present; start an investigation from a live alert to create one']
    };
  }
  try {
    const rows = await listTable('soc_investigations', limit, 'updated_at');
    sources.push('postgres.soc_investigations');
    return {
      investigations: rows.map((row) => ({
        id: row.id,
        alert_id: row.alert_id,
        status: row.status || 'investigating',
        owner: row.owner || null,
        created_at: row.created_at || null,
        updated_at: row.updated_at || null,
        alert: row.alert_snapshot?.alert || null
      })),
      sources,
      warnings: []
    };
  } catch (error) {
    return {
      investigations: [],
      sources,
      warnings: [`postgres.soc_investigations unavailable: ${safeMessage(error)}`]
    };
  }
}

async function registerDiscoveredIntegrations(registry, warnings) {
  if (!(await tableExists('integrations'))) {
    warnings.push('integrations table unavailable; discovery returned live registry only');
    return { persisted: 0 };
  }
  let persisted = 0;
  for (const item of registry) {
    try {
      const existing = await db('integrations').where({ id: item.id }).first();
      const row = {
        id: item.id,
        name: item.name,
        type: item.type,
        vendor: String(item.vendor || 'custom').toLowerCase().replace(/\s+/g, '_'),
        status: item.health === 'healthy' || item.health === 'green' ? 'connected' : 'error',
        health_score: item.health === 'healthy' || item.health === 'green' ? 100 : item.health === 'degraded' || item.health === 'yellow' ? 60 : 0,
        last_sync: new Date(),
        events_received: item.records || 0,
        config: JSON.stringify({ endpoint: item.endpoint, container: item.container, warning: item.warning || null }),
        updated_at: new Date()
      };
      if (existing) {
        await db('integrations').where({ id: item.id }).update(row);
      } else {
        row.created_at = new Date();
        await db('integrations').insert(row);
      }
      persisted += 1;
    } catch (error) {
      warnings.push(`Failed to persist ${item.id}: ${safeMessage(error)}`);
    }
  }
  return { persisted };
}

router.get('/health', async (req, res) => {
  const warnings = [];
  const sources = [];
  const databaseHealthy = await safeDb('postgres.connection', () => db.checkConnection(), warnings, sources);
  const redisHealthy = redis.isConnected();
  sources.push('redis.connection');
  const data = {
    service: 'cybersoc-backend',
    database: Boolean(databaseHealthy),
    redis: Boolean(redisHealthy),
    auth_configured: Boolean(process.env.JWT_SECRET),
    default_credential_warning: 'Default Wazuh credentials are development-only and must be changed before production.'
  };
  if (!data.auth_configured) warnings.push('JWT_SECRET is not configured');
  if (!redisHealthy) warnings.push('Redis client is not connected');
  send(res, data.database && data.redis && data.auth_configured ? 200 : 503, data, { data_sources: sources, warnings });
});

router.get('/me', (req, res) => {
  send(res, 200, {
    authenticated: Boolean(req.user),
    user: req.user ? { id: req.user.id || null, email: req.user.email || null, role: req.user.role || null } : null
  }, { data_sources: ['request.jwt'], warnings: req.user ? [] : ['No authenticated user context supplied'] });
});

router.get('/integrations/status', async (req, res) => {
  const result = await discoverIntegrations();
  send(res, 200, result, { data_sources: ['docker-compose-service-catalog', 'live-health-probes'], warnings: result.warnings });
});

router.get('/soc/integrations/registry', async (req, res) => {
  const result = await discoverIntegrations();
  send(res, 200, result.registry, { data_sources: ['docker-compose-service-catalog', 'live-health-probes'], warnings: result.warnings });
});

router.post('/soc/admin/register-integrations', requireAdminOrLocal, async (req, res) => {
  const result = await discoverIntegrations();
  const warnings = [...result.warnings];
  const persisted = await registerDiscoveredIntegrations(result.registry, warnings);
  logger.info('Integration registry refresh requested', { persisted: persisted.persisted, actor: req.user?.id || 'localhost-bootstrap' });
  send(res, 200, { ...result, ...persisted }, { data_sources: ['live-health-probes', 'postgres.integrations'], warnings });
});

router.post('/soc/admin/sync-wazuh-threat-events', requireAdminOrLocal, async (req, res) => {
  const result = await syncWazuhAlertsToThreatEvents(req.query.limit || req.body?.limit || 500);
  logger.info('Wazuh alerts synced into threat_events', {
    inserted: result.inserted,
    updated: result.updated,
    skipped: result.skipped,
    actor: req.user?.id || 'localhost-bootstrap'
  });
  send(res, result.warnings.length ? 207 : 200, {
    inserted: result.inserted,
    updated: result.updated,
    skipped: result.skipped,
    total_seen: result.total_seen || 0,
    truthfulness: 'Rows are persisted only from real Wazuh Indexer alert documents; no synthetic events are generated.'
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: result.warnings.length ? 'degraded' : 'ok',
    freshness: buildFreshness(result.latest_event_at, result.warnings)
  });
});

router.get('/soc/source-health', async (req, res) => {
  const result = await discoverIntegrations();
  send(res, 200, {
    summary: result.summary,
    sources: result.registry.map((item) => ({
      id: item.id,
      name: item.name,
      status: item.status,
      health: item.health,
      last_checked: item.last_checked,
      warning: item.warning || null
    }))
  }, { data_sources: ['live-health-probes'], warnings: result.warnings });
});

router.get('/incidents', async (req, res) => {
  const result = await loadIncidentsContract(Math.min(Number(req.query.limit || 250), 500));
  send(res, 200, {
    total: result.incidents.length,
    incidents: result.incidents,
    local_workflow: true,
    thehive_optional: true
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: result.incidents.length ? 'ok' : 'empty'
  });
});

router.get('/cases', async (req, res) => {
  const result = await loadIncidentsContract(Math.min(Number(req.query.limit || 250), 500));
  send(res, 200, {
    total: result.incidents.length,
    cases: result.incidents.map((incident) => ({
      ...incident,
      case_type: incident.source_type === 'thehive' ? 'thehive' : 'local_incident'
    })),
    note: 'Cases are backed by local incident records unless TheHive synchronization is configured and healthy.'
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: result.incidents.length ? 'ok' : 'empty'
  });
});

router.get('/investigations', async (req, res) => {
  const result = await loadInvestigationsContract(Math.min(Number(req.query.limit || 250), 500));
  send(res, 200, {
    total: result.investigations.length,
    investigations: result.investigations
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: result.investigations.length ? 'ok' : 'empty'
  });
});

router.get('/assets/summary', async (req, res) => {
  const result = await loadAssetsWithWazuh();
  const total = result.assets.length;
  const byStatus = {};
  const byCriticality = {};
  const byOs = {};
  let enrolled = 0;
  let activeAgents = 0;

  result.assets.forEach((asset) => {
    const status = asset.wazuh_agent_status || asset.status || 'unknown';
    const criticality = asset.criticality || 'unknown';
    const os = asset.os || asset.platform || 'unknown';
    byStatus[status] = (byStatus[status] || 0) + 1;
    byCriticality[criticality] = (byCriticality[criticality] || 0) + 1;
    byOs[os] = (byOs[os] || 0) + 1;
    if (asset.wazuh_agent_id) enrolled += 1;
    if (String(asset.wazuh_agent_status || '').toLowerCase() === 'active') activeAgents += 1;
  });

  send(res, 200, {
    total,
    wazuh_enrolled: enrolled,
    wazuh_active: activeAgents,
    never_enrolled: Math.max(0, total - enrolled),
    by_status: byStatus,
    by_criticality: byCriticality,
    by_os: byOs
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: total ? 'ok' : 'empty'
  });
});

router.get('/log-sources', async (req, res) => {
  const integrations = await discoverIntegrations();
  const syslogEvents = await countTable('threat_events', (q) => q.where('source', 'like', '%syslog%')).catch(() => null);
  const sources = integrations.registry.map((item) => ({
    id: item.id,
    name: item.name,
    type: item.type,
    vendor: item.vendor,
    status: item.status,
    health: item.health,
    endpoint: item.endpoint,
    container: item.container,
    last_checked: item.last_checked,
    records: item.id === 'syslog-ingestion' ? syslogEvents : item.records,
    warning: item.warning || null
  }));
  send(res, 200, {
    total: sources.length,
    sources,
    syslog_events_recorded: syslogEvents,
    remediation: [
      'Forward firewall, WAF, VPN, EDR, and identity logs to configured collectors.',
      'Use /api/soc/admin/register-integrations to refresh the live registry.'
    ]
  }, {
    data_sources: ['live-health-probes', 'postgres.threat_events'],
    warnings: [
      ...integrations.warnings,
      syslogEvents === null ? 'Could not calculate syslog event count from persisted threat_events records' : null
    ].filter(Boolean),
    status: integrations.summary.unavailable ? 'degraded' : 'ok'
  });
});

router.get('/parser-quality', async (req, res) => {
  const alertResult = await loadNormalizedAlerts(250);
  const threatEventCount = await countTable('threat_events').catch(() => null);
  const parserStats = await db('threat_events')
    .select(db.raw(`
      count(*)::int as total_events,
      count(*) filter (where normalized_type is not null)::int as normalized_events,
      count(*) filter (where parser_name is not null)::int as parser_named_events,
      count(*) filter (where parser_quality is not null)::int as parser_quality_events,
      avg(parser_quality)::float as avg_parser_quality
    `))
    .first()
    .catch(() => null);
  const totalEvents = Number(parserStats?.total_events || threatEventCount || 0);
  const normalizedEvents = Number(parserStats?.normalized_events || 0);
  const parserQualityEvents = Number(parserStats?.parser_quality_events || 0);
  const parserQualityScore = parserQualityEvents > 0
    ? Number(parserStats.avg_parser_quality)
    : (totalEvents > 0 ? Number(((normalizedEvents / totalEvents) * 100).toFixed(2)) : null);
  send(res, 200, {
    summary: {
      parser_quality_score: parserQualityScore,
      parsed_events: normalizedEvents,
      unparsed_events: totalEvents > 0 ? Math.max(0, totalEvents - normalizedEvents) : 0,
      observed_alerts: alertResult.alerts.length,
      persisted_threat_events: totalEvents,
      parser_named_events: Number(parserStats?.parser_named_events || 0),
      parser_quality_events: parserQualityEvents
    },
    findings: [],
    remediation: [
      totalEvents > 0 ? 'Review unparsed events and parser quality distribution by source.' : 'Forward parsed syslog/Wazuh/backend events into threat_events to calculate parser quality.',
      'Track parsed versus unparsed events per source to enable SOC data-quality SLAs.'
    ]
  }, {
    data_sources: [...alertResult.sources, 'postgres.threat_events'],
    warnings: [
      ...alertResult.warnings,
      totalEvents > 0 ? null : 'No threat_events records are currently available; parser quality score remains null'
    ],
    status: totalEvents > 0 ? 'ok' : 'awaiting_data',
    freshness: alertResult.freshness
  });
});

router.get('/data-quality', async (req, res) => {
  const alertResult = await loadNormalizedAlerts(250);
  const integrations = await discoverIntegrations();
  const qualityStats = await db('threat_events')
    .select(db.raw(`
      count(*)::int as total_events,
      count(*) filter (where normalized_type is not null)::int as normalized_type_events,
      count(*) filter (where vendor is not null or product is not null)::int as vendor_product_events,
      count(*) filter (where src_ip is not null or dst_ip is not null or source is not null or destination is not null)::int as contextual_events,
      max(timestamp) as latest_event_at
    `))
    .first()
    .catch(() => null);
  const totalEvents = Number(qualityStats?.total_events || 0);
  const normalizedTypeEvents = Number(qualityStats?.normalized_type_events || 0);
  const vendorProductEvents = Number(qualityStats?.vendor_product_events || 0);
  const contextualEvents = Number(qualityStats?.contextual_events || 0);
  const qualityScore = totalEvents > 0
    ? Number((((normalizedTypeEvents + vendorProductEvents + contextualEvents) / (totalEvents * 3)) * 100).toFixed(2))
    : null;
  send(res, 200, {
    summary: {
      quality_score: qualityScore,
      latest_event_at: qualityStats?.latest_event_at || alertResult.freshness.latest_event_at,
      event_freshness_state: alertResult.freshness.state,
      connected_sources: integrations.summary.connected,
      degraded_sources: integrations.summary.degraded,
      unavailable_sources: integrations.summary.unavailable,
      persisted_threat_events: totalEvents,
      normalized_type_events: normalizedTypeEvents,
      vendor_product_events: vendorProductEvents,
      contextual_events: contextualEvents
    },
    source_warnings: [...new Set([...alertResult.warnings, ...integrations.warnings])],
    remediation: [
      totalEvents > 0 ? 'Improve records missing normalized type, vendor/product, or source/destination context.' : 'Forward live events into threat_events to calculate data completeness.',
      'Resolve degraded integrations and stale telemetry sources listed in source_warnings.'
    ]
  }, {
    data_sources: [...new Set([...alertResult.sources, 'live-health-probes'])],
    warnings: [
      ...new Set([
        ...alertResult.warnings,
        ...integrations.warnings,
        totalEvents > 0 ? null : 'Data quality score is null because threat_events contains no records'
      ])
    ].filter(Boolean),
    status: integrations.summary.unavailable || alertResult.freshness.state === 'stale' ? 'degraded' : 'ok',
    freshness: alertResult.freshness
  });
});

router.get('/soc/digital-twin', async (req, res) => {
  const assetResult = await loadAssetsWithWazuh();
  const integrationResult = await discoverIntegrations();
  const alertResult = await loadNormalizedAlerts(100);
  const openIncidents = await countTable('incidents', (q) => q.whereIn('status', ['open', 'investigating', 'contained'])).catch(() => null);
  const nodes = [
    ...integrationResult.registry.map((item) => ({ id: item.id, label: item.name, type: item.type, status: item.health, warning: item.warning || null })),
    ...assetResult.assets.map((asset) => ({ id: asset.id, label: asset.hostname || asset.name, type: 'asset', status: asset.wazuh_agent_status || asset.status, ip: asset.ip }))
  ];
  const edges = assetResult.assets
    .filter((asset) => asset.wazuh_agent_id)
    .map((asset) => ({ from: asset.id, to: 'wazuh-manager', type: 'agent-telemetry' }));
  const sourceHealth = {
    summary: integrationResult.summary,
    sources: integrationResult.registry.map((item) => ({
      id: item.id,
      name: item.name,
      status: item.status,
      health: item.health,
      last_checked: item.last_checked,
      remediation: item.warning ? `Fix ${item.name}: ${item.warning}` : null,
      warning: item.warning || null
    }))
  };
  const lifecycle = [
    { id: 'collect', label: 'Collect', status: integrationResult.summary.connected ? 'healthy' : 'degraded', count: alertResult.total },
    { id: 'normalize', label: 'Normalize', status: alertResult.alerts.length ? 'healthy' : 'awaiting_data', count: alertResult.alerts.length },
    { id: 'detect', label: 'Detect', status: alertResult.alerts.length ? 'healthy' : 'awaiting_data', count: alertResult.alerts.length },
    { id: 'triage', label: 'Triage', status: openIncidents ? 'healthy' : 'awaiting_data', count: openIncidents || 0 },
    { id: 'contain', label: 'Contain', status: 'awaiting_data', count: 0 },
    { id: 'recover', label: 'Recover', status: 'awaiting_data', count: 0 },
    { id: 'lessons', label: 'Lessons Learned', status: 'awaiting_data', count: 0 }
  ];
  const data = {
    kpi: {
      events_24h: alertResult.alerts.length,
      alerts_24h: alertResult.alerts.length,
      open_incidents: openIncidents,
      telemetry_sources: integrationResult.summary.connected,
      assets_modeled: assetResult.assets.length,
      integrations: integrationResult.summary.total,
      source_views: [...new Set([...assetResult.sources, ...alertResult.sources, 'live-health-probes'])].length
    },
    summary: {
      events24h: alertResult.alerts.length,
      alerts24h: alertResult.alerts.length,
      openIncidents,
      sources: integrationResult.summary.connected,
      assets: assetResult.assets.length,
      integrations: integrationResult.summary.total
    },
    lifecycle,
    nodes: lifecycle.map((item) => ({ id: item.id, label: item.label, type: 'lifecycle', status: item.status, count: item.count })),
    topology: { nodes, edges },
    source_health: sourceHealth,
    sources: sourceHealth.sources,
    asset_intelligence: { assets: assetResult.assets, summary: { total: assetResult.assets.length, enrolled: assetResult.assets.filter((asset) => asset.wazuh_agent_id).length } },
    assets: assetResult.assets,
    integration_truthfulness: { integrations: integrationResult.registry, summary: integrationResult.summary },
    integrations: integrationResult.registry,
    recommendations: [
      ...(alertResult.alerts.length ? [] : ['Forward live Wazuh/syslog telemetry to populate the operational lifecycle.']),
      ...(integrationResult.warnings.length ? integrationResult.warnings.map((warning) => `Resolve integration warning: ${warning}`) : [])
    ]
  };
  const warnings = [...assetResult.warnings, ...integrationResult.warnings, ...alertResult.warnings];
  send(res, 200, data, {
    data_sources: [...new Set([...assetResult.sources, ...alertResult.sources, 'live-health-probes'])],
    warnings,
    status: warnings.length ? 'degraded' : 'ok',
    freshness: alertResult.freshness
  });
});

router.get('/soc/geolocation/status', async (req, res) => {
  const status = await geoStatus();
  const warnings = [];
  if (!status.mmdb_path) warnings.push('GeoIP MMDB is not configured or not mounted');
  if (!status.geoip2_installed) warnings.push('geoip2 package is not installed');
  send(res, 200, status, { data_sources: ['filesystem', 'node-module-resolution'], warnings, status: warnings.length ? 'not_configured' : 'ok' });
});

router.get('/soc/performance', async (req, res) => {
  const warnings = [];
  const sources = [];
  const alertResult = await loadNormalizedAlerts(500);
  warnings.push(...alertResult.warnings);
  sources.push(...alertResult.sources);
  const openIncidents = await safeDb('postgres.incidents.open', () => countTable('incidents', (q) => q.whereIn('status', ['open', 'investigating', 'contained'])), warnings, sources);
  const casesCreated24h = await safeDb('postgres.incidents.created_24h', () => countTable('incidents', (q) => q.where('created_at', '>', db.raw("now() - interval '24 hours'"))), warnings, sources);
  const casesClosed24h = await safeDb('postgres.incidents.closed_24h', () => countTable('incidents', (q) => q.where('closed_at', '>', db.raw("now() - interval '24 hours'"))), warnings, sources);
  const mttdMinutes = await safeDb('postgres.alerts.mttd_minutes', async () => {
    if (!(await tableExists('alerts'))) return null;
    const row = await db('alerts')
      .whereNotNull('first_seen')
      .whereNotNull('created_at')
      .avg({ value: db.raw('extract(epoch from (created_at - first_seen)) / 60') })
      .first();
    return row?.value == null ? null : Number(Number(row.value).toFixed(2));
  }, warnings, sources);
  const mttaMinutes = await safeDb('postgres.soc_investigations.mtta_minutes', async () => {
    if (!(await tableExists('soc_investigations'))) return null;
    const row = await db('soc_investigations')
      .whereRaw("(alert_snapshot->'alert'->>'timestamp') ~ '^\\d{4}-\\d{2}-\\d{2}'")
      .avg({ value: db.raw("extract(epoch from (created_at - ((alert_snapshot->'alert'->>'timestamp')::timestamptz))) / 60") })
      .first();
    return row?.value == null ? null : Number(Number(row.value).toFixed(2));
  }, warnings, sources);
  const mttrMinutes = await safeDb('postgres.incidents.mttr_minutes', async () => {
    if (!(await tableExists('incidents'))) return null;
    const row = await db('incidents')
      .whereNotNull('created_at')
      .where((query) => query.whereNotNull('resolved_at').orWhereNotNull('closed_at'))
      .avg({ value: db.raw('extract(epoch from (coalesce(resolved_at, closed_at) - created_at)) / 60') })
      .first();
    return row?.value == null ? null : Number(Number(row.value).toFixed(2));
  }, warnings, sources);
  const slaBreaches = await safeDb('postgres.incidents.sla_breaches', () =>
    countTable('incidents', (q) => q
      .whereNotNull('sla_due_at')
      .whereNotIn('status', ['closed', 'resolved'])
      .where('sla_due_at', '<', db.raw('now()'))), warnings, sources);
  const slaAttainmentPct = await safeDb('postgres.incidents.sla_attainment_pct', async () => {
    if (!(await tableExists('incidents'))) return null;
    const row = await db('incidents')
      .select(db.raw(`
        count(*) filter (where coalesce(resolved_at, closed_at) is not null and sla_due_at is not null)::int as eligible,
        count(*) filter (where coalesce(resolved_at, closed_at) is not null and sla_due_at is not null and coalesce(resolved_at, closed_at) <= sla_due_at)::int as met
      `))
      .first();
    const eligible = Number(row?.eligible || 0);
    if (!eligible) return null;
    return Number(((Number(row?.met || 0) / eligible) * 100).toFixed(2));
  }, warnings, sources);
  const agentsResult = await wazuhRequest('/agents?limit=500');
  if (agentsResult.warning) warnings.push(agentsResult.warning);
  if (agentsResult.ok) sources.push('wazuh-manager.agents');
  const vulnerabilities = await indexerRequest('/wazuh-states-vulnerabilities-*/_count', { query: { match_all: {} } });
  if (vulnerabilities.warning) warnings.push(vulnerabilities.warning);
  if (vulnerabilities.ok) sources.push('wazuh-indexer.vulnerabilities');
  const sca = await searchWazuhAlerts({ terms: { 'rule.groups': ['sca'] } }, 0);
  if (sca.warning) warnings.push(sca.warning);
  if (sca.ok) sources.push('wazuh-indexer.sca-alerts');
  const prometheus = await httpProbe({ id: 'prometheus', name: 'Prometheus', type: 'metrics', vendor: 'Prometheus', endpoint: process.env.PROMETHEUS_READY_URL || 'http://172.19.0.1:9090/-/ready', container: 'cybersoc-prometheus' });
  if (prometheus.warning) warnings.push(`Prometheus: ${prometheus.warning}`);
  sources.push('prometheus.ready');

  const severity = { critical: 0, high: 0, medium: 0, low: 0 };
  alertResult.alerts.forEach((alert) => { severity[normalizeSeverity(alert.severity)] += 1; });
  const wazuhAgents = itemsFromWazuh(agentsResult).map(normalizeAgent);
  const kpi = {
    alerts_24h: alertResult.alerts.length,
    critical_alerts_24h: severity.critical,
    high_alerts_24h: severity.high,
    open_incidents: openIncidents,
    cases_created_24h: casesCreated24h,
    cases_closed_24h: casesClosed24h,
    mttd_minutes: mttdMinutes,
    mtta_minutes: mttaMinutes,
    mttr_minutes: mttrMinutes,
    sla_attainment_pct: slaAttainmentPct,
    wazuh_agents_total: agentsResult.ok ? wazuhAgents.length : null,
    wazuh_agents_active: agentsResult.ok ? wazuhAgents.filter((agent) => String(agent.status).toLowerCase() === 'active').length : null,
    wazuh_sca_failed: sca.ok ? totalFromIndexer(sca) : null,
    wazuh_vulnerabilities: vulnerabilities.ok ? Number(vulnerabilities.data?.count || 0) : null
  };
  const trendBuckets = new Map();
  alertResult.alerts.forEach((alert) => {
    const ts = alert.timestamp ? new Date(alert.timestamp) : null;
    if (!ts || Number.isNaN(ts.getTime())) return;
    const hour = new Date(ts);
    hour.setMinutes(0, 0, 0);
    const key = hour.toISOString();
    trendBuckets.set(key, (trendBuckets.get(key) || 0) + 1);
  });
  const trend = Array.from(trendBuckets.entries()).sort(([a], [b]) => a.localeCompare(b)).map(([timestamp, alerts]) => ({ timestamp, alerts }));
  send(res, 200, {
    kpi,
    kpis: kpi,
    trend,
    performanceTrend: trend,
    severity,
    sla: {
      target_mttd_minutes: 15,
      target_mtta_minutes: 30,
      target_mttr_minutes: 240,
      attainment_pct: slaAttainmentPct,
      breaches: slaBreaches || 0
    },
    data_source_status: {
      wazuh: agentsResult.ok ? 'healthy' : 'degraded',
      wazuh_indexer: alertResult.sources.includes('wazuh-indexer.wazuh-alerts-*') ? 'healthy' : 'degraded',
      postgres: 'healthy',
      prometheus: prometheus.health
    },
    prometheus
  }, {
    data_sources: [...new Set(sources)],
    warnings: [...new Set([
      ...warnings,
      mttdMinutes === null ? 'MTTD unavailable: no alerts with first_seen and created_at timestamps' : null,
      mttaMinutes === null ? 'MTTA unavailable: no investigations with alert timestamps' : null,
      mttrMinutes === null ? 'MTTR unavailable: no resolved or closed incidents with completion timestamps' : null,
      slaAttainmentPct === null ? 'SLA attainment unavailable: no resolved or closed incidents with SLA due dates' : null
    ].filter(Boolean))],
    status: warnings.length ? 'degraded' : 'ok',
    freshness: alertResult.freshness
  });
});

router.get('/soc/attack-map', async (req, res) => {
  const alertResult = await loadNormalizedAlerts(500);
  const geo = await geoStatus();
  const observed = [];
  alertResult.alerts.forEach((alert) => {
    const ips = new Set([alert.src_ip, alert.dst_ip, ...extractIps(alert.description)].filter(Boolean));
    ips.forEach((ip) => {
      observed.push({
        id: `${alert.id}-${ip}`,
        timestamp: alert.timestamp,
        ip,
        scope: isPrivateIp(ip) ? 'internal' : 'public',
        severity: alert.severity,
        source_label: alert.source_product || alert.source,
        attack_type: alert.title,
        description: alert.description,
        alert_id: alert.id
      });
    });
  });
  const publicEvents = observed.filter((item) => item.scope === 'public');
  const internalOnlyCount = observed.filter((item) => item.scope === 'internal').length;
  const warnings = [...alertResult.warnings];
  if (!geo.configured) warnings.push('GeoIP not configured; map plotting disabled until a licensed MMDB is mounted and geoip2 is installed');
  if (!publicEvents.length) warnings.push('No public IP threat telemetry available in current live Wazuh/syslog/backend feeds');
  send(res, 200, {
    geoip: geo,
    event_source_status: {
      wazuh_indexer: alertResult.sources.includes('wazuh-indexer.wazuh-alerts-*') ? 'healthy' : 'degraded',
      syslog_ingestion: 'healthy',
      postgres: alertResult.sources.includes('postgres.alerts') ? 'healthy' : 'awaiting_data'
    },
    public_ip_event_count: publicEvents.length,
    internal_only_count: internalOnlyCount,
    last_event_time: alertResult.freshness.latest_event_at,
    attacks: geo.configured ? publicEvents : [],
    public_ip_events: publicEvents.slice(0, 100),
    internal_events_sample: observed.filter((item) => item.scope === 'internal').slice(0, 25),
    setup_instructions: [
      'Configure GEOIP_MMDB=/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb or mount /usr/share/GeoIP/GeoLite2-City.mmdb',
      'Install the geoip2 package in the backend image if map plotting is required',
      'Forward firewall, WAF, VPN, and internet-edge syslog events to UDP/TCP 5514'
    ],
    empty_state: publicEvents.length ? null : 'No public IP threat telemetry available'
  }, {
    data_sources: alertResult.sources,
    warnings,
    status: geo.configured && publicEvents.length ? 'ok' : 'degraded',
    freshness: alertResult.freshness
  });
});

router.get('/soc/global-attack-map', async (req, res, next) => {
  req.url = '/soc/attack-map';
  return router.handle(req, res, next);
});

async function sendAlertList(req, res) {
  const limit = Math.min(Number(req.query.limit || 250), 500);
  const result = await loadNormalizedAlerts(limit);
  const summary = summarizeAlerts(result.alerts);
  send(res, 200, {
    total: result.total,
    alerts: result.alerts,
    latest_event_at: result.freshness.latest_event_at,
    queue_age_seconds: summary.queue_age_seconds,
    severity: summary.severity,
    source_counts: summary.source_counts,
    workflow: {
      start_investigation: true,
      create_incident: true,
      local_incident_fallback: true,
      thehive_optional: true
    }
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    status: result.alerts.length ? 'ok' : 'empty',
    freshness: result.freshness
  });
}

async function sendAlertDetail(req, res) {
  const result = await findNormalizedAlert(req.params.id);
  if (!result.alert) {
    return send(res, 404, {
      reason: 'Alert not found in live Wazuh indexer or persisted PostgreSQL alerts',
      alert_id: req.params.id
    }, {
      status: 'not_found',
      data_sources: result.sources,
      warnings: result.warnings,
      freshness: result.freshness
    });
  }
  return send(res, 200, {
    alert: result.alert,
    evidence: result.alert.raw || {},
    workflow: workflowActions(true)
  }, {
    data_sources: result.sources,
    warnings: result.warnings,
    freshness: result.freshness
  });
}

router.get('/alerts', sendAlertList);
router.get('/soc/alerts/lifecycle', sendAlertList);

router.get('/alerts/:id', sendAlertDetail);
router.get('/soc/alerts/:id', sendAlertDetail);

router.post('/alerts/:id/start-investigation', requireAdminOrLocal, async (req, res) => {
  const result = await findNormalizedAlert(req.params.id);
  if (!result.alert) {
    return send(res, 404, { reason: 'Alert not found; investigation was not created' }, {
      status: 'not_found',
      data_sources: result.sources,
      warnings: result.warnings,
      freshness: result.freshness
    });
  }

  try {
    await ensureWorkflowTables();
    const investigationId = `investigation-${crypto.createHash('sha1').update(result.alert.id).digest('hex').slice(0, 12)}`;
    const existing = await db('soc_investigations').where({ id: investigationId }).first();
    const snapshot = {
      alert: result.alert,
      standards: {
        incident_lifecycle: ['preparation', 'detection_analysis', 'containment', 'eradication', 'recovery', 'lessons_learned'],
        frameworks: ['NIST SP 800-61', 'FIRST/CERT', 'MITRE ATT&CK']
      }
    };
    if (existing) {
      await db('soc_investigations').where({ id: investigationId }).update({ updated_at: new Date(), alert_snapshot: snapshot });
    } else {
      await db('soc_investigations').insert({
        id: investigationId,
        alert_id: result.alert.id,
        status: 'investigating',
        owner: req.user?.id || null,
        alert_snapshot: snapshot,
        created_at: new Date(),
        updated_at: new Date()
      });
    }
    await auditAction('alert_investigation_started', result.alert.id, req.user?.id || 'localhost-bootstrap', { investigation_id: investigationId });
    return send(res, 200, {
      exact_status: existing ? 'investigation_updated' : 'investigation_started',
      investigation_id: investigationId,
      alert_id: result.alert.id,
      alert: result.alert,
      next_steps: [
        'Validate source evidence and affected asset',
        'Classify using NIST SP 800-61 detection and analysis',
        'Create or link incident if response coordination is required'
      ]
    }, {
      data_sources: [...result.sources, 'postgres.soc_investigations', 'postgres.soc_action_audit'],
      warnings: result.warnings,
      freshness: result.freshness
    });
  } catch (error) {
    return send(res, 500, { reason: 'Investigation workflow failed without exposing stack trace' }, {
      status: 'error',
      data_sources: result.sources,
      warnings: [...result.warnings, safeMessage(error)],
      freshness: result.freshness,
      success: false
    });
  }
});

async function createIncidentRoute(req, res) {
  const result = await findNormalizedAlert(req.params.id);
  if (!result.alert) {
    return send(res, 404, { reason: 'Alert not found; incident was not created' }, {
      status: 'not_found',
      data_sources: result.sources,
      warnings: result.warnings,
      freshness: result.freshness
    });
  }

  try {
    const outcome = await createOrLinkIncidentFromAlert(result.alert, req.user?.id || 'localhost-bootstrap');
    return send(res, outcome.created ? 201 : 200, {
      exact_status: outcome.created ? 'local_incident_created' : 'existing_incident_linked',
      incident: outcome.incident,
      incidentId: outcome.incident.id,
      incidentNumber: outcome.incident.incident_number,
      alert_id: result.alert.id,
      thehive_status: 'not_configured_or_optional',
      note: 'Local incident workflow completed from live alert evidence. TheHive case creation is optional and depends on configured credentials.'
    }, {
      data_sources: [...result.sources, 'postgres.incidents', 'postgres.soc_action_audit'],
      warnings: result.warnings,
      freshness: result.freshness
    });
  } catch (error) {
    return send(res, 500, { reason: 'Incident workflow failed without exposing stack trace' }, {
      status: 'error',
      data_sources: result.sources,
      warnings: [...result.warnings, safeMessage(error)],
      freshness: result.freshness,
      success: false
    });
  }
}

router.post('/alerts/:id/create-incident', requireAdminOrLocal, createIncidentRoute);
router.post('/soc/alerts/:id/create-incident', requireAdminOrLocal, createIncidentRoute);

router.get('/assets', async (req, res) => {
  const result = await loadAssetsWithWazuh();
  send(res, 200, result.assets, { data_sources: result.sources, warnings: result.warnings, status: result.assets.length ? 'ok' : 'empty' });
});

router.get('/assets/:id', async (req, res) => {
  const result = await loadAssetsWithWazuh();
  const asset = result.assets.find((item) => item.id === req.params.id || item.wazuh_agent_id === req.params.id);
  if (!asset) return send(res, 404, { reason: 'Asset not found in PostgreSQL assets or Wazuh agents' }, { status: 'not_found', data_sources: result.sources, warnings: result.warnings });
  send(res, 200, asset, { data_sources: result.sources, warnings: result.warnings });
});

router.get('/assets/:id/agent-status', async (req, res) => {
  const result = await loadAssetsWithWazuh();
  const asset = result.assets.find((item) => item.id === req.params.id || item.wazuh_agent_id === req.params.id);
  if (!asset) return send(res, 404, { status: 'unknown', reason: 'Asset not found' }, { status: 'not_found', data_sources: result.sources, warnings: result.warnings });
  send(res, 200, {
    asset_id: asset.id,
    wazuh_agent_id: asset.wazuh_agent_id,
    status: asset.wazuh_agent_status || 'never_enrolled',
    last_keepalive: asset.last_keepalive,
    group: asset.group,
    enrollment_status: asset.enrollment_status
  }, { data_sources: result.sources, warnings: result.warnings });
});

router.post('/assets/:id/deploy-agent', requireAdminOrLocal, express.json(), async (req, res) => {
  const mode = req.body?.mode || 'generate_command';
  const os = String(req.body?.os || 'linux').toLowerCase();
  const agentGroup = req.body?.agent_group || 'default';
  const managerHost = req.body?.manager_host || process.env.WAZUH_MANAGER_HOST || 'cybersoc-wazuh-manager-1';
  const warnings = [];
  if (!['generate_command', 'remote_execute'].includes(mode)) {
    return send(res, 400, { exact_status: 'invalid_mode' }, { status: 'error', warnings: ['mode must be generate_command or remote_execute'] });
  }
  if (mode === 'remote_execute') {
    return send(res, 400, {
      exact_status: 'remote_execute_not_configured',
      reason: 'SSH/WinRM credential integration is not configured. No remote command was executed.'
    }, { status: 'not_configured', warnings: ['Remote deployment requires securely configured SSH/WinRM credentials'] });
  }

  const groupArgLinux = agentGroup ? ` WAZUH_AGENT_GROUP='${String(agentGroup).replace(/'/g, '')}'` : '';
  const commands = {
    linux: `curl -sO https://packages.wazuh.com/4.x/apt/pool/main/w/wazuh-agent/wazuh-agent_4.7.0-1_amd64.deb && sudo WAZUH_MANAGER='${managerHost}'${groupArgLinux} dpkg -i ./wazuh-agent_4.7.0-1_amd64.deb && sudo systemctl daemon-reload && sudo systemctl enable --now wazuh-agent`,
    windows: `msiexec.exe /i wazuh-agent-4.7.0-1.msi /q WAZUH_MANAGER='${managerHost}' WAZUH_AGENT_GROUP='${agentGroup}' && NET START WazuhSvc`,
    macos: `curl -sO https://packages.wazuh.com/4.x/macos/wazuh-agent-4.7.0-1.pkg && sudo installer -pkg wazuh-agent-4.7.0-1.pkg -target / && sudo /Library/Ossec/bin/wazuh-control start`
  };
  const command = commands[os];
  if (!command) {
    return send(res, 400, { exact_status: 'unsupported_os' }, { status: 'error', warnings: ['os must be linux, windows, or macos'] });
  }
  logger.info('Wazuh agent deployment command generated', { assetId: req.params.id, os, mode, agentGroup, actor: req.user?.id || 'localhost-bootstrap' });
  warnings.push('Command generation only; enrollment status must be verified from Wazuh Manager after execution');
  send(res, 200, {
    asset_id: req.params.id,
    mode,
    os,
    agent_group: agentGroup,
    manager_host: managerHost,
    generated_command: command,
    prerequisites: [
      'Endpoint can resolve and reach the Wazuh Manager enrollment/agent ports',
      'Run with local administrator/root privileges',
      'Use organization-approved package distribution and certificate validation controls'
    ],
    validation_steps: [
      'Wait for the agent service to start',
      `Query GET /api/assets/${req.params.id}/agent-status`,
      'Confirm the agent appears active in Wazuh Manager before marking deployment complete'
    ],
    exact_status: 'command_generated_not_executed'
  }, { data_sources: ['request', 'wazuh-manager-address-env'], warnings });
});

router.get('/wazuh/summary', async (req, res) => {
  const warnings = [];
  const sources = [];
  const manager = await wazuhRequest('/manager/status');
  const agents = await wazuhRequest('/agents/summary/status');
  const info = await wazuhRequest('/manager/info');
  const indexer = await indexerRequest('/_cluster/health');
  [manager, agents, info].forEach((item) => {
    if (item.warning) warnings.push(item.warning);
    if (item.ok) sources.push('wazuh-manager-api');
  });
  if (indexer.warning) warnings.push(indexer.warning);
  if (indexer.ok) sources.push('wazuh-indexer');
  send(res, 200, {
    manager: manager.data?.data || null,
    agents: agents.data?.data || null,
    manager_info: info.data?.data || null,
    indexer: indexer.data || null,
    dashboard_url: wazuhConfig().uiUrl
  }, { data_sources: [...new Set(sources)], warnings, status: warnings.length ? 'degraded' : 'ok' });
});

router.get('/wazuh/agents', async (req, res) => {
  const result = await wazuhRequest('/agents?limit=500');
  send(res, result.ok ? 200 : 503, itemsFromWazuh(result).map(normalizeAgent), { data_sources: result.ok ? ['wazuh-manager.agents'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? 'ok' : 'degraded' });
});

router.get('/wazuh/alerts', async (req, res) => {
  const result = await searchWazuhAlerts({ range: { timestamp: { gte: 'now-24h' } } }, Number(req.query.limit || 100));
  const hits = result.data?.hits?.hits?.map((hit) => ({ id: hit._id, index: hit._index, ...hit._source })) || [];
  send(res, result.ok ? 200 : 503, { total: totalFromIndexer(result), alerts: hits }, { data_sources: result.ok ? ['wazuh-indexer.wazuh-alerts-*'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (hits.length ? 'ok' : 'empty') : 'degraded' });
});

async function wazuhAlertCategory(res, query, sourceName) {
  const result = await searchWazuhAlerts(query, 100);
  const hits = result.data?.hits?.hits?.map((hit) => ({ id: hit._id, index: hit._index, ...hit._source })) || [];
  send(res, result.ok ? 200 : 503, { total: totalFromIndexer(result), items: hits }, { data_sources: result.ok ? [sourceName] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (hits.length ? 'ok' : 'empty') : 'degraded' });
}

router.get('/wazuh/vulnerabilities', async (req, res) => {
  const result = await indexerRequest('/wazuh-states-vulnerabilities-*/_search', { size: 100, sort: [{ '@timestamp': { order: 'desc', unmapped_type: 'date' } }], query: { match_all: {} } });
  const hits = result.data?.hits?.hits?.map((hit) => ({ id: hit._id, index: hit._index, ...hit._source })) || [];
  send(res, result.ok ? 200 : 503, { total: totalFromIndexer(result), vulnerabilities: hits }, { data_sources: result.ok ? ['wazuh-indexer.wazuh-states-vulnerabilities-*'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (hits.length ? 'ok' : 'empty') : 'degraded' });
});
router.get('/wazuh/sca', async (req, res) => wazuhAlertCategory(res, { terms: { 'rule.groups': ['sca'] } }, 'wazuh-indexer.sca-alerts'));
router.get('/wazuh/fim', async (req, res) => wazuhAlertCategory(res, { exists: { field: 'syscheck' } }, 'wazuh-indexer.fim-alerts'));
router.get('/wazuh/mitre', async (req, res) => wazuhAlertCategory(res, { exists: { field: 'rule.mitre.id' } }, 'wazuh-indexer.mitre-alerts'));
router.get('/wazuh/active-response', async (req, res) => wazuhAlertCategory(res, { terms: { 'rule.groups': ['active_response'] } }, 'wazuh-indexer.active-response-alerts'));

router.get('/thehive/status', async (req, res) => {
  const check = await httpProbe({ id: 'thehive', name: 'TheHive', type: 'case-management', vendor: 'StrangeBee', endpoint: 'http://thehive:9000/api/status', container: 'cybersoc-thehive-1' });
  send(res, 200, check, { data_sources: ['thehive.http'], warnings: [check.warning].filter(Boolean), status: check.health });
});
router.get('/misp/status', async (req, res) => {
  const check = await httpProbe({ id: 'misp', name: 'MISP', type: 'threat-intel', vendor: 'MISP', endpoint: 'https://misp/users/login', container: 'cybersoc-misp-1', headers: { Accept: 'text/html' } });
  send(res, 200, check, { data_sources: ['misp.https'], warnings: [check.warning].filter(Boolean), status: check.health });
});
router.get('/cortex/status', async (req, res) => {
  const check = await httpProbe({ id: 'cortex', name: 'Cortex', type: 'response', vendor: 'TheHive Project', endpoint: 'http://cortex:9001/api/status', container: 'cybersoc-cortex-1' });
  send(res, 200, check, { data_sources: ['cortex.http'], warnings: [check.warning].filter(Boolean), status: check.health });
});
router.get('/prometheus/status', async (req, res) => {
  const check = await httpProbe({ id: 'prometheus', name: 'Prometheus', type: 'metrics', vendor: 'Prometheus', endpoint: process.env.PROMETHEUS_READY_URL || 'http://172.19.0.1:9090/-/ready', container: 'cybersoc-prometheus' });
  send(res, 200, check, { data_sources: ['prometheus.ready'], warnings: [check.warning].filter(Boolean), status: check.health });
});
router.get('/ingestion/status', async (req, res) => {
  const syslog = await tcpProbe({ id: 'syslog-ingestion', name: 'Syslog Ingestion', type: 'ingestion', vendor: 'CyberSOC', host: '127.0.0.1', port: Number(process.env.SYSLOG_PORT || 5514), container: 'cybersoc-platform-backend-1' });
  send(res, 200, { syslog }, { data_sources: ['tcp-probe'], warnings: [syslog.warning].filter(Boolean), status: syslog.health });
});
router.get('/syslog/status', async (req, res) => {
  const syslog = await tcpProbe({ id: 'syslog-ingestion', name: 'Syslog Ingestion', type: 'ingestion', vendor: 'CyberSOC', host: '127.0.0.1', port: Number(process.env.SYSLOG_PORT || 5514), container: 'cybersoc-platform-backend-1' });
  const eventCount = await countTable('threat_events', (q) => q.where('source', 'like', '%syslog%')).catch(() => null);
  send(res, 200, { listener: syslog, events_recorded: eventCount }, { data_sources: ['tcp-probe', 'postgres.threat_events'], warnings: [syslog.warning, eventCount === null ? 'Could not calculate syslog event count from persisted records' : null].filter(Boolean), status: syslog.health });
});

router.get('/soc/system-health', async (req, res) => {
  const result = await discoverIntegrations();
  const serviceMap = Object.fromEntries(result.registry.map((item) => [item.id, item.health]));
  send(res, 200, {
    services: serviceMap,
    summary: result.summary
  }, { data_sources: ['live-health-probes'], warnings: result.warnings, status: result.summary.unavailable ? 'degraded' : 'ok' });
});

router.get('/soc/wazuh/status', async (req, res) => {
  const warnings = [];
  const sources = [];
  const manager = await wazuhRequest('/manager/status');
  const agents = await wazuhRequest('/agents/summary/status');
  const indexer = await indexerRequest('/_cluster/health');
  [manager, agents].forEach((item) => {
    if (item.warning) warnings.push(item.warning);
    if (item.ok) sources.push('wazuh-manager-api');
  });
  if (indexer.warning) warnings.push(indexer.warning);
  if (indexer.ok) sources.push('wazuh-indexer');
  send(res, 200, {
    manager: manager.data?.data || null,
    agents: agents.data?.data || null,
    indexer: indexer.data || null,
    dashboard_url: wazuhConfig().uiUrl
  }, { data_sources: [...new Set(sources)], warnings, status: warnings.length ? 'degraded' : 'ok' });
});

router.get('/soc/wazuh/agents', async (req, res) => {
  const result = await wazuhRequest('/agents?limit=500');
  const agents = itemsFromWazuh(result).map(normalizeAgent);
  send(res, result.ok ? 200 : 503, {
    summary: {
      total_agents: agents.length,
      active_agents: agents.filter((agent) => agent.status === 'active').length,
      disconnected_agents: agents.filter((agent) => agent.status === 'disconnected').length
    },
    endpoints: agents
  }, { data_sources: result.ok ? ['wazuh-manager.agents'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (agents.length ? 'ok' : 'empty') : 'degraded' });
});

router.get('/soc/wazuh/agents/:id', async (req, res) => {
  const result = await wazuhRequest(`/agents?agents_list=${encodeURIComponent(req.params.id)}`);
  const agent = itemsFromWazuh(result).map(normalizeAgent)[0] || null;
  if (!agent) return send(res, 404, { reason: 'Wazuh agent not found' }, { data_sources: result.ok ? ['wazuh-manager.agents'] : [], warnings: [result.warning].filter(Boolean), status: 'not_found' });
  send(res, 200, { agent }, { data_sources: ['wazuh-manager.agents'], warnings: [result.warning].filter(Boolean) });
});

router.get('/soc/wazuh/alerts', async (req, res) => {
  const result = await searchWazuhAlerts({ range: { timestamp: { gte: 'now-24h' } } }, 100);
  const latestAlerts = result.data?.hits?.hits?.map((hit) => ({ id: hit._id, index: hit._index, ...hit._source })) || [];
  send(res, result.ok ? 200 : 503, {
    total: totalFromIndexer(result),
    latestAlerts
  }, { data_sources: result.ok ? ['wazuh-indexer.wazuh-alerts-*'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (latestAlerts.length ? 'ok' : 'empty') : 'degraded' });
});

router.get('/soc/wazuh/vulnerabilities', async (req, res) => {
  const result = await indexerRequest('/wazuh-states-vulnerabilities-*/_search', { size: 100, query: { match_all: {} } });
  const vulnerabilities = result.data?.hits?.hits?.map((hit) => ({ id: hit._id, index: hit._index, ...hit._source })) || [];
  send(res, result.ok ? 200 : 503, { vulnerabilities, total: totalFromIndexer(result) }, { data_sources: result.ok ? ['wazuh-indexer.wazuh-states-vulnerabilities-*'] : [], warnings: [result.warning].filter(Boolean), status: result.ok ? (vulnerabilities.length ? 'ok' : 'empty') : 'degraded' });
});

router.get('/soc/wazuh/sca', async (req, res) => wazuhAlertCategory(res, { terms: { 'rule.groups': ['sca'] } }, 'wazuh-indexer.sca-alerts'));
router.get('/soc/wazuh/fim', async (req, res) => wazuhAlertCategory(res, { exists: { field: 'syscheck' } }, 'wazuh-indexer.fim-alerts'));

router.get('/soc/global-attack-map', async (req, res) => {
  const result = await searchWazuhAlerts({ exists: { field: 'data.geoip.location' } }, 100);
  const points = (result.data?.hits?.hits || [])
    .map((hit) => hit._source)
    .filter((source) => source?.data?.geoip?.location)
    .map((source) => ({
      lat: source.data.geoip.location.lat,
      lon: source.data.geoip.location.lon,
      srcip: source.data.srcip || null,
      severity: source.rule?.level || null,
      timestamp: source.timestamp || null
    }));
  send(res, result.ok ? 200 : 503, {
    points,
    message: points.length ? null : 'No public IP telemetry available'
  }, { data_sources: result.ok ? ['wazuh-indexer.geoip-alerts'] : [], warnings: [result.warning, points.length ? null : 'No public IP telemetry available'].filter(Boolean), status: result.ok ? (points.length ? 'ok' : 'empty') : 'degraded' });
});

module.exports = router;
