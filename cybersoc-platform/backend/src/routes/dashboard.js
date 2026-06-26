const express = require('express');
const { dashboardStats } = require('../services/dataStore');
const db = require('../config/database');

const router = express.Router();

function nowIso() {
  return new Date().toISOString();
}

function severityOf(row = {}) {
  const text = String(row.severity || row.level || row.priority || row.status || '').toLowerCase();
  const numeric = Number(row.rule_level || row.rule?.level || row.level || row.score || 0);
  if (text.includes('critical') || numeric >= 12) return 'critical';
  if (text.includes('high') || numeric >= 8) return 'high';
  if (text.includes('medium') || text.includes('med') || numeric >= 4) return 'medium';
  if (text.includes('low') || numeric > 0) return 'low';
  return 'info';
}

function timeOf(row = {}) {
  return row.timestamp || row.created_at || row.updated_at || row.last_seen || row.last_sync || null;
}

function titleOf(row = {}) {
  return row.title || row.name || row.type || row.description || row.summary || row.message || 'Security event';
}

function entityOf(row = {}) {
  return row.hostname || row.agent_name || row.agent?.name || row.asset || row.host || row.ip || row.source || row.src_ip || row.source_ip || row.user || row.destination || row.target || 'unknown entity';
}

function riskScore(row = {}) {
  const direct = Number(row.risk_score || row.risk || row.score || row.asset_risk || row.entity_risk || row.cvss || row.cvss_score || 0);
  if (Number.isFinite(direct) && direct > 0) return Math.max(0, Math.min(100, Math.round(direct)));
  const severity = severityOf(row);
  if (severity === 'critical') return 95;
  if (severity === 'high') return 78;
  if (severity === 'medium') return 52;
  if (severity === 'low') return 24;
  return 0;
}

function geoPoint(row = {}) {
  const raw = row.raw_data && typeof row.raw_data === 'object' ? row.raw_data : {};
  const candidates = [
    row.geo,
    row.src_geo,
    row.source_geo,
    row.destination_geo,
    row.source?.geo,
    row.destination?.geo,
    raw.geo,
    raw.src_geo,
    raw.source_geo,
    raw.destination_geo
  ].filter(Boolean);

  for (const geo of candidates) {
    const lat = Number(geo.lat ?? geo.latitude ?? geo.location?.lat);
    const lon = Number(geo.lon ?? geo.lng ?? geo.longitude ?? geo.location?.lon ?? geo.location?.lng);
    if (Number.isFinite(lat) && Number.isFinite(lon) && lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180 && (lat !== 0 || lon !== 0)) {
      return { lat, lon };
    }
  }

  return null;
}

function latestTime(...groups) {
  const values = groups.flat().map(timeOf).filter(Boolean).map((value) => new Date(value).getTime()).filter(Number.isFinite);
  if (!values.length) return null;
  return new Date(Math.max(...values)).toISOString();
}

async function safe(label, warnings, fn, fallback = []) {
  try {
    return await fn();
  } catch (error) {
    warnings.push(`${label} unavailable: ${error.message}`);
    return fallback;
  }
}

function normalizeAlerts(alerts, threatEvents) {
  const normalizedAlerts = alerts.map((alert) => ({
    id: alert.id,
    title: alert.title || alert.description || 'Alert',
    severity: severityOf(alert),
    status: alert.status || 'active',
    source: alert.source,
    entity: entityOf(alert),
    description: alert.description || '',
    timestamp: alert.created_at || alert.updated_at,
    raw: alert
  }));

  const normalizedEvents = threatEvents.map((event) => ({
    id: event.id,
    title: event.type || event.description || 'Threat event',
    severity: severityOf(event),
    status: event.status || 'active',
    source: event.source,
    destination: event.destination,
    entity: entityOf(event),
    description: event.description || '',
    timestamp: event.timestamp || event.created_at,
    geo: geoPoint(event),
    raw: event
  }));

  return [...normalizedAlerts, ...normalizedEvents]
    .sort((a, b) => new Date(b.timestamp || 0).getTime() - new Date(a.timestamp || 0).getTime())
    .slice(0, 250);
}

function mostActiveEntities(alertRows) {
  const grouped = new Map();
  for (const alert of alertRows) {
    const entity = entityOf(alert);
    if (!entity || entity === 'unknown entity') continue;
    const current = grouped.get(entity) || { entity, count: 0, critical: 0, high: 0, last_seen: null };
    current.count += 1;
    if (severityOf(alert) === 'critical') current.critical += 1;
    if (severityOf(alert) === 'high') current.high += 1;
    const ts = timeOf(alert);
    if (ts && (!current.last_seen || new Date(ts).getTime() > new Date(current.last_seen).getTime())) current.last_seen = ts;
    grouped.set(entity, current);
  }
  return Array.from(grouped.values()).sort((a, b) => b.count - a.count).slice(0, 10);
}

function buildTopology(assets, alertRows, integrations) {
  const nodes = [];
  const nodeAliases = new Map();
  const edges = [];
  const addNode = (node) => {
    const id = String(node.id || node.ip || node.hostname || node.name || '').trim();
    if (!id || nodeAliases.has(id)) return;
    const full = { id, label: node.label || node.hostname || node.name || node.ip || id, type: node.type || 'asset', status: node.status || node.health || 'unknown', ip: node.ip || null, risk_score: riskScore(node), source: node.source || 'assets' };
    nodes.push(full);
    [full.id, full.label, full.ip, node.hostname, node.name].filter(Boolean).forEach((alias) => nodeAliases.set(String(alias), full.id));
  };

  assets.forEach((asset) => addNode({ ...asset, label: asset.name || asset.hostname || asset.ip, source: 'assets' }));

  const edgeKeys = new Set();
  const addEdge = (source, target, attrs = {}) => {
    if (!source || !target || source === target) return;
    const sourceId = nodeAliases.get(String(source)) || String(source);
    const targetId = nodeAliases.get(String(target)) || String(target);
    if (!nodeAliases.has(sourceId)) addNode({ id: sourceId, label: sourceId, type: 'observed-entity', source: 'alerts' });
    if (!nodeAliases.has(targetId)) addNode({ id: targetId, label: targetId, type: 'observed-entity', source: 'alerts' });
    const key = `${sourceId}->${targetId}->${attrs.type || 'observed'}`;
    if (edgeKeys.has(key)) {
      const existing = edges.find((edge) => edge.id === key);
      if (existing) existing.count += Number(attrs.count || 1);
      return;
    }
    edgeKeys.add(key);
    edges.push({ id: key, source: sourceId, target: targetId, type: attrs.type || 'observed', count: Number(attrs.count || 1), severity: attrs.severity || null, source_data: attrs.source_data || 'alerts' });
  };

  alertRows.forEach((alert) => addEdge(alert.source || alert.entity, alert.destination || alert.asset || alert.target, { type: 'alert', severity: severityOf(alert), source_data: 'alerts' }));
  integrations.forEach((integration) => {
    const linked = integration.config?.asset_id || integration.config?.host || integration.config?.hostname || integration.config?.ip;
    if (linked) addEdge(integration.name || integration.id, linked, { type: 'integration', source_data: 'integrations' });
  });

  const mode = edges.length ? 'asset-alert-relationships' : nodes.length ? 'asset-inventory' : 'empty';
  return { mode, nodes: nodes.slice(0, 100), edges: edges.slice(0, 160), inventory_summary: { assets: assets.length, integrations: integrations.length, observed_entities: nodes.filter((node) => node.source === 'alerts').length } };
}

function buildWatchlist(alertRows, assets) {
  const fromAlerts = mostActiveEntities(alertRows).map((item) => ({
    name: item.entity,
    meta: `${item.count} recent detections, ${item.critical} critical, ${item.high} high`,
    score: Math.min(100, item.critical * 25 + item.high * 15 + item.count * 2),
    reason: 'Derived from real alert concentration',
    source: 'alerts'
  }));
  const fromAssets = assets
    .filter((asset) => riskScore(asset) > 0)
    .map((asset) => ({
      name: asset.name || asset.hostname || asset.ip || asset.id,
      meta: [asset.ip, asset.owner || asset.type || asset.criticality].filter(Boolean).join(' / '),
      score: riskScore(asset),
      reason: 'Derived from real asset risk fields',
      source: 'assets'
    }));
  return [...fromAlerts, ...fromAssets].sort((a, b) => b.score - a.score).slice(0, 10);
}

function buildDecisionCenter(alertRows, incidents) {
  const incidentRows = incidents
    .filter((incident) => ['critical', 'high'].includes(severityOf(incident)) || ['open', 'investigating'].includes(String(incident.status || '').toLowerCase()))
    .map((incident) => ({
      source: 'incident-priority',
      title: incident.title || incident.incident_number || 'Incident',
      entity: incident.owner || incident.assigned_to || incident.source_id || 'unassigned',
      severity: severityOf(incident),
      detail: `Incident ${incident.status || 'open'}${incident.due_at ? `, due ${incident.due_at}` : ''}`,
      timestamp: incident.updated_at || incident.created_at
    }));
  const alertItems = alertRows
    .filter((alert) => ['critical', 'high'].includes(severityOf(alert)))
    .map((alert) => ({
      source: 'alert-triage',
      title: titleOf(alert),
      entity: entityOf(alert),
      severity: severityOf(alert),
      detail: 'Prioritized from real alert telemetry. No AI decision packet was returned by backend.',
      timestamp: timeOf(alert)
    }));
  return [...incidentRows, ...alertItems].sort((a, b) => new Date(b.timestamp || 0).getTime() - new Date(a.timestamp || 0).getTime()).slice(0, 10);
}

async function buildCommandCenter() {
  const warnings = [];
  const [alerts, threatEvents, assets, incidents, integrations, vulnerabilities, responses] = await Promise.all([
    safe('alerts', warnings, () => db('alerts').select('*').orderBy('created_at', 'desc').limit(150)),
    safe('threat_events', warnings, () => db('threat_events').select('*').where('timestamp', '>', db.raw("now() - interval '30 days'")).orderBy('timestamp', 'desc').limit(150)),
    safe('assets', warnings, () => db('assets').select('*').orderBy('last_seen', 'desc').limit(300)),
    safe('incidents', warnings, () => db('incidents').select('*').orderBy('updated_at', 'desc').limit(100)),
    safe('integrations', warnings, () => db('integrations').select('*').orderBy('updated_at', 'desc').limit(100)),
    safe('asset_vulnerabilities', warnings, () => db('asset_vulnerabilities').select('*').whereNotIn('status', ['resolved', 'accepted', 'false_positive']).orderBy('last_seen', 'desc').limit(150)),
    safe('playbook_executions', warnings, () => db('playbook_executions').select('*').orderBy('started_at', 'desc').limit(50))
  ]);

  const recentAlerts = normalizeAlerts(alerts, threatEvents);
  const criticalHigh = recentAlerts.filter((alert) => ['critical', 'high'].includes(severityOf(alert))).length;
  const topology = buildTopology(assets, recentAlerts, integrations);
  const lastUpdated = latestTime(recentAlerts, assets, incidents, integrations, responses) || nowIso();
  const geoPoints = recentAlerts.map((alert) => ({ alert_id: alert.id, title: alert.title, severity: alert.severity, geo: geoPoint(alert.raw || alert) || alert.geo || null, timestamp: alert.timestamp })).filter((item) => item.geo);

  return {
    summary: {
      recent_alerts: recentAlerts.length,
      critical_high_alerts: criticalHigh,
      monitored_assets: assets.length,
      disconnected_assets: assets.filter((asset) => String(asset.status || '').toLowerCase().includes('offline') || String(asset.status || '').toLowerCase().includes('disconnect')).length,
      open_cases: incidents.filter((incident) => !['resolved', 'closed'].includes(String(incident.status || '').toLowerCase())).length,
      vulnerabilities: vulnerabilities.length,
      critical_vulnerabilities: vulnerabilities.filter((item) => severityOf(item) === 'critical').length,
      topology_nodes: topology.nodes.length,
      topology_edges: topology.edges.length,
      connected_integrations: integrations.filter((item) => String(item.status || '').toLowerCase() === 'connected').length
    },
    attack_surface: {
      recent_alerts_count: recentAlerts.length,
      critical_high_count: criticalHigh,
      most_active_entities: mostActiveEntities(recentAlerts),
      geo_points: geoPoints,
      detections: recentAlerts.slice(0, 12),
      last_updated: lastUpdated
    },
    topology,
    decision_center: buildDecisionCenter(recentAlerts, incidents),
    watchlist: buildWatchlist(recentAlerts, assets),
    telemetry: {
      alerts: recentAlerts.length,
      assets: assets.length,
      cases: incidents.length,
      responses: responses.length,
      integrations: integrations.length,
      vulnerabilities: vulnerabilities.length
    },
    recent_alerts: recentAlerts.slice(0, 25),
    cases: incidents.slice(0, 20),
    responses: responses.slice(0, 20),
    backend_status: {
      status: warnings.length ? 'degraded' : 'live',
      sources: ['alerts', 'threat_events', 'assets', 'incidents', 'integrations', 'asset_vulnerabilities', 'playbook_executions'],
      topology_mode: topology.mode
    },
    warnings,
    last_updated: lastUpdated
  };
}

router.get('/stats', async (req, res) => {
  try {
    const stats = await dashboardStats();
    res.json(stats);
  } catch (error) {
    res.status(503).json({
      success: false,
      message: 'Dashboard data unavailable'
    });
  }
});

router.get('/command-center', async (req, res) => {
  try {
    const payload = await buildCommandCenter();
    res.json({ success: true, ...payload });
  } catch (error) {
    res.status(503).json({
      success: false,
      summary: {},
      attack_surface: { recent_alerts_count: 0, critical_high_count: 0, most_active_entities: [], geo_points: [], detections: [] },
      topology: { mode: 'empty', nodes: [], edges: [], inventory_summary: {} },
      decision_center: [],
      watchlist: [],
      telemetry: {},
      recent_alerts: [],
      cases: [],
      responses: [],
      backend_status: { status: 'unavailable' },
      warnings: [error.message],
      last_updated: nowIso()
    });
  }
});

module.exports = router;
module.exports.buildCommandCenter = buildCommandCenter;
