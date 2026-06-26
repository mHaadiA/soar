const express = require('express');
const fs = require('fs');
const path = require('path');
const db = require('../config/database');

const router = express.Router();

function nowIso() {
  return new Date().toISOString();
}

function hasRows(value) {
  return Array.isArray(value) ? value.length > 0 : Boolean(value && typeof value === 'object' ? Object.keys(value).length : value);
}

function inferFreshness({ warnings, lastUpdatedAt, hasData, configured = true, hardStatus }) {
  if (hardStatus) {
    return hardStatus;
  }

  if (!configured) {
    return 'not_configured';
  }

  if (!hasData) {
    return 'empty';
  }

  if (!lastUpdatedAt) {
    return warnings.length ? 'stale' : 'fresh';
  }

  const ageMinutes = Math.round((Date.now() - new Date(lastUpdatedAt).getTime()) / 60000);
  if (!Number.isFinite(ageMinutes)) {
    return warnings.length ? 'stale' : 'fresh';
  }

  if (ageMinutes <= 15) {
    return 'live';
  }

  if (ageMinutes <= 240) {
    return 'fresh';
  }

  return warnings.length ? 'stale' : 'fresh';
}

function buildEnvelope(data, extra = {}) {
  const warnings = extra.warnings || [];
  const sourceViews = extra.sourceViews || [];
  const sourceServices = extra.sourceServices || [];
  const configured = extra.configured !== false;
  const hasData = extra.hasData !== undefined ? extra.hasData : hasRows(data);
  const freshness = {
    status: inferFreshness({
      warnings,
      lastUpdatedAt: extra.lastUpdatedAt,
      hasData,
      configured,
      hardStatus: extra.freshnessStatus
    }),
    lastEventAt: extra.lastUpdatedAt || null,
    ageSeconds: extra.lastUpdatedAt ? Math.round((Date.now() - new Date(extra.lastUpdatedAt).getTime()) / 1000) : null,
    warnings
  };

  return {
    success: true,
    generatedAt: nowIso(),
    freshness,
    sourceViews,
    sourceServices,
    data,
    // Backward-compatible fields for older frontend callers.
    warnings,
    dataFreshness: {
      lastUpdatedAt: extra.lastUpdatedAt || null,
      eventFreshnessMinutes: freshness.ageSeconds ? Math.round(freshness.ageSeconds / 60) : null
    }
  };
}

async function safeRaw(sql, sourceViews, warnings, label) {
  try {
    const result = await db.raw(sql);
    sourceViews.push(label || 'raw-query');
    return result.rows || [];
  } catch (error) {
    warnings.push(`${label || 'query'} unavailable: ${error.message}`);
    return [];
  }
}

async function safeRawWithBindings(sql, bindings, sourceViews, warnings, label) {
  try {
    const result = await db.raw(sql, bindings);
    sourceViews.push(label || 'raw-query');
    return result.rows || [];
  } catch (error) {
    warnings.push(`${label || 'query'} unavailable: ${error.message}`);
    return [];
  }
}

async function safeTable(table, sourceViews, warnings, limit = 100, orderBy = 'created_at', orderDir = 'desc') {
  try {
    const rows = await db(table).select('*').orderBy(orderBy, orderDir).limit(limit);
    sourceViews.push(table);
    return rows;
  } catch (error) {
    warnings.push(`table ${table} unavailable: ${error.message}`);
    return [];
  }
}

function parseTimestamp(value) {
  const ts = new Date(value || 0).getTime();
  return Number.isFinite(ts) ? ts : 0;
}

function coerceJson(value, fallback = {}) {
  if (value == null || value === '') {
    return fallback;
  }

  if (typeof value === 'object') {
    return value;
  }

  if (typeof value === 'string') {
    try {
      return JSON.parse(value);
    } catch {
      return fallback;
    }
  }

  return fallback;
}

function dashboardUidMap() {
  const dashboardsDir = path.resolve(process.cwd(), 'grafana-dashboards');
  const files = fs.existsSync(dashboardsDir) ? fs.readdirSync(dashboardsDir).filter((file) => file.endsWith('.json')) : [];
  return files.map((file) => {
    try {
      const parsed = JSON.parse(fs.readFileSync(path.join(dashboardsDir, file), 'utf8'));
      return {
        file,
        uid: parsed.uid || '',
        title: parsed.title || file.replace('.json', ''),
        url: parsed.uid ? `${process.env.GRAFANA_BASE_URL || '/grafana'}/d/${parsed.uid}` : process.env.GRAFANA_BASE_URL || '/grafana'
      };
    } catch {
      return {
        file,
        uid: '',
        title: file.replace('.json', ''),
        url: process.env.GRAFANA_BASE_URL || '/grafana'
      };
    }
  });
}

function listReports() {
  const reportsRoot = path.resolve(process.cwd(), 'reports');
  if (!fs.existsSync(reportsRoot)) {
    return [];
  }

  const categories = fs.readdirSync(reportsRoot).filter((item) => fs.statSync(path.join(reportsRoot, item)).isDirectory());
  const out = [];

  categories.forEach((category) => {
    const dir = path.join(reportsRoot, category);
    const files = fs.readdirSync(dir).filter((name) => /\.(md|txt|json|csv)$/i.test(name));
    files
      .map((name) => {
        const absolute = path.join(dir, name);
        const stat = fs.statSync(absolute);
        return {
          category,
          name,
          relativePath: `reports/${category}/${name}`,
          modifiedAt: stat.mtime.toISOString(),
          sizeBytes: stat.size
        };
      })
      .sort((a, b) => parseTimestamp(b.modifiedAt) - parseTimestamp(a.modifiedAt))
      .slice(0, 50)
      .forEach((entry) => out.push(entry));
  });

  return out.sort((a, b) => parseTimestamp(b.modifiedAt) - parseTimestamp(a.modifiedAt)).slice(0, 200);
}

const INTEGRATION_PROTOCOL_CATALOG = [
  {
    id: 'syslog_udp_tcp',
    label: 'Syslog UDP/TCP',
    supportMode: 'native',
    status: 'implemented',
    notes: 'Backed by SyslogService on the configured listener port. TLS syslog is not implemented in this codebase.',
    mappedTypes: ['syslog', 'firewall', 'waf', 'edr', 'ndr', 'siem']
  },
  {
    id: 'rest_api',
    label: 'REST / JSON API',
    supportMode: 'native',
    status: 'implemented',
    notes: 'Backed by the generic polling connector with bearer, basic, and X-API-Key auth.',
    mappedTypes: ['siem', 'edr', 'ndr', 'firewall', 'waf', 'cloud', 'hci', 'sandbox', 'ztna', 'pam', 'deception', 'sdn', 'identity', 'case_management', 'xdr', 'mail_security', 'proxy']
  },
  {
    id: 'webhook',
    label: 'Webhook Push',
    supportMode: 'native',
    status: 'implemented',
    notes: 'Backed by the integration webhook ingest route with optional shared-secret validation.',
    mappedTypes: ['siem', 'edr', 'ndr', 'firewall', 'waf', 'cloud', 'hci', 'sandbox', 'ztna', 'pam', 'deception', 'sdn', 'identity', 'case_management', 'xdr', 'mail_security', 'proxy']
  },
  {
    id: 'stix_misp',
    label: 'STIX / MISP Threat Intel Pull',
    supportMode: 'native',
    status: 'implemented',
    notes: 'Backed by threat-intel polling for generic STIX-style feeds and MISP REST patterns.',
    mappedTypes: ['threat_intel']
  },
  {
    id: 'cef_leef',
    label: 'CEF / LEEF over existing collectors',
    supportMode: 'generic',
    status: 'partial',
    notes: 'Can be ingested through syslog or webhook paths and normalized generically. No dedicated CEF/LEEF parser is present.',
    mappedTypes: ['syslog', 'siem', 'firewall']
  },
  {
    id: 'json_hec',
    label: 'JSON / HEC-style payloads',
    supportMode: 'generic',
    status: 'partial',
    notes: 'Can be carried through REST or webhook ingestion. No dedicated Splunk HEC handshake is implemented.',
    mappedTypes: ['siem', 'xdr', 'edr']
  },
  {
    id: 'snmp_trap',
    label: 'SNMP Trap',
    supportMode: 'planned',
    status: 'missing',
    notes: 'No SNMP trap listener exists in the current backend.',
    mappedTypes: ['firewall', 'network']
  },
  {
    id: 'netflow_sflow_ipfix',
    label: 'NetFlow / sFlow / IPFIX',
    supportMode: 'planned',
    status: 'missing',
    notes: 'No flow collector exists in the current backend.',
    mappedTypes: ['ndr', 'network']
  }
];

const OEM_CAPABILITY_CATALOG = [
  {
    vendor: 'sangfor',
    label: 'Sangfor',
    products: ['EDR', 'NDR', 'HCI', 'Cloud'],
    protocols: ['syslog_udp_tcp', 'rest_api', 'webhook'],
    mappedTypes: ['edr', 'ndr', 'hci', 'cloud'],
    supportMode: 'native_plus_generic'
  },
  {
    vendor: 'fortinet',
    label: 'Fortinet',
    products: ['FortiGate Firewall', 'FortiWeb WAF', 'FortiAnalyzer', 'FortiSandbox', 'FortiDeceptor', 'FortiZTNA', 'FortiPAM'],
    protocols: ['syslog_udp_tcp', 'rest_api', 'webhook', 'cef_leef'],
    mappedTypes: ['firewall', 'waf', 'siem', 'sandbox', 'deception', 'ztna', 'pam'],
    supportMode: 'native_plus_generic'
  },
  {
    vendor: 'huawei',
    label: 'Huawei',
    products: ['SDN', 'FabricInsight', 'CloudFabric'],
    protocols: ['rest_api', 'syslog_udp_tcp', 'webhook'],
    mappedTypes: ['sdn', 'ndr', 'cloud'],
    supportMode: 'native_plus_generic'
  },
  {
    vendor: 'cisco',
    label: 'Cisco',
    products: ['ASA', 'Firepower', 'Secure Firewall', 'Meraki', 'ISE', 'Umbrella'],
    protocols: ['syslog_udp_tcp', 'rest_api', 'webhook', 'cef_leef'],
    mappedTypes: ['firewall', 'ndr', 'identity', 'proxy'],
    supportMode: 'native_plus_generic'
  },
  {
    vendor: 'wazuh',
    label: 'Wazuh',
    products: ['Manager', 'Indexer', 'Dashboard', 'Agent Telemetry'],
    protocols: ['rest_api', 'syslog_udp_tcp'],
    mappedTypes: ['siem', 'edr'],
    supportMode: 'platform_integration'
  },
  {
    vendor: 'thehive',
    label: 'TheHive',
    products: ['Case Management'],
    protocols: ['rest_api', 'webhook'],
    mappedTypes: ['case_management'],
    supportMode: 'platform_integration'
  },
  {
    vendor: 'cortex',
    label: 'Cortex',
    products: ['Analyzer / Responder'],
    protocols: ['rest_api'],
    mappedTypes: ['threat_intel', 'xdr'],
    supportMode: 'platform_integration'
  },
  {
    vendor: 'misp',
    label: 'MISP',
    products: ['Threat Intel / IOC Exchange'],
    protocols: ['stix_misp', 'rest_api'],
    mappedTypes: ['threat_intel'],
    supportMode: 'platform_integration'
  },
  {
    vendor: 'custom',
    label: 'Custom / Other OEMs',
    products: ['Generic REST API', 'Generic Syslog Source', 'Generic Webhook Source'],
    protocols: ['syslog_udp_tcp', 'rest_api', 'webhook', 'cef_leef', 'json_hec'],
    mappedTypes: ['siem', 'edr', 'ndr', 'firewall', 'waf', 'cloud', 'hci', 'sandbox', 'ztna', 'pam', 'deception', 'sdn', 'identity', 'case_management', 'xdr', 'mail_security', 'proxy'],
    supportMode: 'generic'
  }
];

function normalizeIntegrationState(value) {
  const text = String(value || '').toLowerCase();
  if (!text) return 'not_configured';
  if (['connected', 'healthy', 'ok', 'live', 'fresh'].includes(text)) return 'healthy';
  if (['error', 'failed'].includes(text)) return 'error';
  if (['stale', 'degraded'].includes(text)) return 'stale';
  if (['partial'].includes(text)) return 'partial';
  if (['implemented', 'available', 'configured'].includes(text)) return 'configured';
  return text;
}

function findIntegrationByPatterns(integrations, patterns) {
  return integrations.find((item) => {
    const composite = `${item.name || ''} ${item.vendor || ''} ${item.type || ''}`.toLowerCase();
    return patterns.some((pattern) => composite.includes(pattern));
  }) || null;
}

async function readPackageVersion(relativePath) {
  try {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(process.cwd(), relativePath), 'utf8'));
    return parsed.version || 'unknown';
  } catch {
    return 'unknown';
  }
}

function deriveLifecycleStatus(status) {
  switch (String(status || '').toLowerCase()) {
    case 'acknowledged':
    case 'triaged':
      return 'triaged';
    case 'investigating':
      return 'investigating';
    case 'contained':
      return 'contained';
    case 'resolved':
    case 'closed':
      return 'resolved';
    case 'suppressed':
    case 'false_positive':
      return 'suppressed_false_positive';
    default:
      return 'open';
  }
}

function buildAlertSafeActions({ hasIncident }) {
  return {
    triage: { enabled: false, reason: 'Use the alert investigation workflow to record triage state.' },
    assignOwner: { enabled: false, reason: 'Owner assignment requires analyst identity context.' },
    createIncident: hasIncident
      ? { enabled: false, reason: 'Alert is already linked to an incident.' }
      : { enabled: true, endpoint: '/api/soc/alerts/:id/create-incident', reason: 'Creates a persisted incident from the selected alert.' },
    markInvestigating: { enabled: false, reason: 'Use /api/alerts/:id/start-investigation for the active investigation workflow.' },
    suppressRequest: { enabled: false, reason: 'Suppression requires a configured rule-change approval workflow.' },
    closeRequest: { enabled: false, reason: 'Closure requires a linked incident or investigation record.' }
  };
}

function buildLifecycleTimeline({ alert, incident }) {
  const base = [
    { stage: 'Ingested', timestamp: alert.created_at || null, note: 'Alert inserted into the SOC queue.' },
    { stage: 'Prioritized / Deduped', timestamp: alert.updated_at || alert.created_at || null, note: 'Rule and queue prioritization completed.' },
    { stage: 'Enriched', timestamp: alert.updated_at || alert.created_at || null, note: 'Context enrichment is sourced from linked records when available.' }
  ];

  const lifecycle = deriveLifecycleStatus(alert.status);

  if (lifecycle === 'triaged' || lifecycle === 'investigating' || lifecycle === 'contained' || lifecycle === 'resolved' || lifecycle === 'suppressed_false_positive') {
    base.push({ stage: 'Triaged', timestamp: alert.updated_at || alert.created_at || null, note: 'Alert moved out of the open queue.' });
  }

  if (lifecycle === 'investigating' || lifecycle === 'contained' || lifecycle === 'resolved') {
    base.push({ stage: 'Investigated', timestamp: alert.updated_at || alert.created_at || null, note: 'Analyst investigation is in progress.' });
  }

  if (incident) {
    base.push({ stage: 'Case Created', timestamp: incident.created_at || incident.updated_at || null, note: incident.incident_number || incident.id });
  }

  base.push({ stage: 'Approval Pending', timestamp: null, note: 'Containment and suppression require an approved backend workflow.' });

  if (lifecycle === 'resolved') {
    base.push({ stage: 'Closed / Handoff', timestamp: alert.updated_at || alert.created_at || null, note: 'Alert resolution or handoff recorded.' });
  }

  return base;
}

async function findWazuhIntegration(sourceViews, warnings) {
  const integrations = await safeTable('integrations', sourceViews, warnings, 250, 'updated_at');
  return integrations.find((integration) => {
    const composite = `${integration.name || ''} ${integration.vendor || ''} ${integration.type || ''}`.toLowerCase();
    return composite.includes('wazuh');
  }) || null;
}

async function missionControl(req, res) {
  const sourceViews = [];
  const warnings = [];
  const counts = await safeRaw(
    `
    select
      (select count(*)::int from threat_events) as total_events,
      (select count(*)::int from threat_events where timestamp > now() - interval '24 hours') as events_24h,
      (select count(*)::int from alerts where severity in ('critical','high') and coalesce(status, 'open') not in ('resolved','closed')) as critical_high_alerts,
      (select count(*)::int from incidents where status in ('open','investigating','contained')) as open_incidents,
      (select count(*)::int from integrations where status = 'connected') as connected_integrations,
      (select count(*)::int from integrations where status <> 'connected') as unhealthy_integrations,
      (select max(timestamp) from threat_events) as last_event_seen
    `,
    sourceViews,
    warnings,
    'mission_control_counts'
  );

  const row = counts[0] || {};
  const dataQualityRows = await safeRaw('select * from vw_day25_data_quality_score limit 1', sourceViews, warnings, 'vw_day25_data_quality_score');
  const detectionRows = await safeRaw('select * from vw_day24_detection_qa_score limit 1', sourceViews, warnings, 'vw_day24_detection_qa_score');
  const complianceRows = await safeRaw('select * from vw_day26_compliance_score limit 1', sourceViews, warnings, 'vw_day26_compliance_score');
  const drRows = await safeRaw('select * from vw_day28_dr_resilience_score limit 1', sourceViews, warnings, 'vw_day28_dr_resilience_score');
  const perfRows = await safeRaw('select * from vw_day29_performance_score limit 1', sourceViews, warnings, 'vw_day29_performance_score');
  const integrations = await safeTable('integrations', sourceViews, warnings, 100, 'updated_at');
  const sourceWarnings = integrations
    .filter((item) => item.status !== 'connected')
    .slice(0, 10)
    .map((item) => ({
      id: item.id,
      name: item.name,
      status: item.status,
      vendor: item.vendor,
      updatedAt: item.updated_at || null
    }));
  const criticalActions = [
    Number(row.critical_high_alerts || 0) > 0
      ? { label: 'Critical / high alerts require triage', target: 'alert-lifecycle', count: Number(row.critical_high_alerts || 0) }
      : null,
    Number(row.open_incidents || 0) > 0
      ? { label: 'Open incidents require case follow-up', target: 'incidents', count: Number(row.open_incidents || 0) }
      : null,
    sourceWarnings.length
      ? { label: 'Disconnected or stale sources require review', target: 'log-sources', count: sourceWarnings.length }
      : null
  ].filter(Boolean);

  const lastEventSeen = row.last_event_seen || null;
  res.json(
    buildEnvelope(
      {
        kpis: {
          activeThreats: Number(row.events_24h || 0),
          criticalHighAlerts: Number(row.critical_high_alerts || 0),
          openIncidents: Number(row.open_incidents || 0),
          connectedIntegrations: Number(row.connected_integrations || 0),
          staleSources: Number(row.unhealthy_integrations || 0),
          dataQualityScore: Number(dataQualityRows[0]?.score || dataQualityRows[0]?.data_quality_score || 0) || null,
          detectionQaScore: Number(detectionRows[0]?.score || detectionRows[0]?.detection_qa_score || 0) || null,
          compliancePercent: Number(complianceRows[0]?.score || complianceRows[0]?.compliance_score || 0) || null,
          drResilienceScore: Number(drRows[0]?.score || drRows[0]?.dr_resilience_score || 0) || null,
          performanceScore: Number(perfRows[0]?.score || perfRows[0]?.performance_score || 0) || null,
          totalEvents: Number(row.total_events || 0)
        },
        missionStatus: [
          { key: 'Ingestion', state: Number(row.events_24h || 0) > 0 ? 'healthy' : 'watch' },
          { key: 'Alerts', state: Number(row.critical_high_alerts || 0) > 0 ? 'attention' : 'healthy' },
          { key: 'Incidents', state: Number(row.open_incidents || 0) > 0 ? 'attention' : 'healthy' },
          { key: 'Sources', state: Number(row.unhealthy_integrations || 0) > 0 ? 'attention' : 'healthy' },
          { key: 'Quality', state: dataQualityRows[0] ? 'healthy' : 'watch' },
          { key: 'Detection QA', state: detectionRows[0] ? 'healthy' : 'watch' },
          { key: 'Compliance', state: complianceRows[0] ? 'healthy' : 'watch' },
          { key: 'Resilience', state: drRows[0] ? 'healthy' : 'watch' }
        ],
        criticalActions,
        sourceWarnings,
        grafana: {
          baseUrl: process.env.GRAFANA_BASE_URL || '/grafana'
        }
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: lastEventSeen,
        hasData: true
      }
    )
  );
}

async function alertLifecycle(req, res) {
  const sourceViews = [];
  const warnings = [];
  const alerts = await safeTable('alerts', sourceViews, warnings, 250, 'created_at');
  const incidents = await safeTable('incidents', sourceViews, warnings, 250, 'updated_at');

  const incidentIndex = new Map(
    incidents
      .filter((incident) => incident.source_id)
      .map((incident) => [incident.source_id, incident])
  );

  const rows = alerts.map((alert) => {
    const incident = incidentIndex.get(alert.id);
    const lifecycle = deriveLifecycleStatus(alert.status);
    return {
      id: alert.id,
      title: alert.title || alert.type || alert.name || alert.id,
      severity: alert.severity || 'unknown',
      status: lifecycle,
      originalStatus: alert.status || null,
      source: alert.source || null,
      sourceType: alert.source_type || null,
      owner: alert.owner || null,
      createdAt: alert.created_at || null,
      updatedAt: alert.updated_at || alert.created_at || null,
      incidentId: incident?.id || null,
      incidentNumber: incident?.incident_number || null,
      description: alert.description || alert.summary || '',
      safeActions: buildAlertSafeActions({ hasIncident: Boolean(incident) }),
      timeline: buildLifecycleTimeline({ alert, incident })
    };
  });

  const counts = ['open', 'triaged', 'investigating', 'contained', 'resolved', 'suppressed_false_positive'].map((status) => ({
    status,
    count: rows.filter((row) => row.status === status).length
  }));

  const latest = rows.reduce((max, row) => (parseTimestamp(row.updatedAt) > parseTimestamp(max) ? row.updatedAt : max), null);

  res.json(
    buildEnvelope(
      {
        summary: {
          total: rows.length,
          withIncidents: rows.filter((row) => row.incidentId).length
        },
        lifecycle: counts,
        alerts: rows
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: latest,
        hasData: rows.length > 0
      }
    )
  );
}

async function alertDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];

  let alert;
  try {
    alert = await db('alerts').where('id', id).first();
    sourceViews.push('alerts');
  } catch (error) {
    return res.status(503).json({ success: false, error: `alerts unavailable: ${error.message}` });
  }

  if (!alert) {
    return res.status(404).json({ success: false, error: 'Alert not found' });
  }

  let incident = null;
  try {
    incident = await db('incidents').where('source_id', id).first();
    sourceViews.push('incidents');
  } catch (error) {
    warnings.push(`incidents unavailable: ${error.message}`);
  }

  let linkedAsset = null;
  try {
    linkedAsset = await db('assets')
      .where('ip', alert.source)
      .orWhere('name', alert.source)
      .first();
    sourceViews.push('assets');
  } catch (error) {
    warnings.push(`assets unavailable: ${error.message}`);
  }

  const relatedAlerts = await safeRawWithBindings(
    `
    select id, title, severity, status, source, created_at
    from alerts
    where source = ?
      and id <> ?
    order by created_at desc
    limit 10
    `,
    [alert.source, id],
    sourceViews,
    warnings,
    'related_alerts_by_source'
  );

  const relatedEvents = await safeRawWithBindings(
    `
    select id, timestamp, severity, type, source, destination, description
    from threat_events
    where source = ? or destination = ?
    order by timestamp desc
    limit 25
    `,
    [alert.source, alert.source],
    sourceViews,
    warnings,
    'related_threat_events'
  );

  const lifecycle = deriveLifecycleStatus(alert.status);
  const alertRecord = {
    id: alert.id,
    title: alert.title || alert.id,
    severity: alert.severity || 'unknown',
    status: lifecycle,
    source: alert.source || null,
    ruleId: null,
    mitreTactic: null,
    mitreTechnique: null,
    description: alert.description || '',
    timestamp: alert.created_at || null,
    srcIp: alert.source || null,
    dstIp: null,
    rawEvent: null,
    parsedFields: {
      source: alert.source || null,
      description: alert.description || '',
      status: alert.status || null
    },
    enrichmentStatus: linkedAsset || incident ? 'partial' : 'missing',
    recommendedAction: incident ? 'Continue case handling in Incidents.' : 'Triage and create an incident if escalation is required.',
    safeActions: buildAlertSafeActions({ hasIncident: Boolean(incident) })
  };

  res.json(
    buildEnvelope(
      {
        alert: alertRecord,
        related: {
          asset: linkedAsset
            ? {
                id: linkedAsset.id,
                name: linkedAsset.name,
                ip: linkedAsset.ip,
                owner: linkedAsset.owner,
                criticality: linkedAsset.criticality
              }
            : null,
          incident: incident
            ? {
                id: incident.id,
                incidentNumber: incident.incident_number,
                status: incident.status,
                owner: incident.owner
              }
            : null,
          alerts: relatedAlerts,
          threatEvents: relatedEvents
        },
        timeline: buildLifecycleTimeline({ alert, incident }),
        rawEvent: null
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: alert.updated_at || alert.created_at || null,
        hasData: true,
        freshnessStatus: incident || linkedAsset ? 'partial' : undefined
      }
    )
  );
}

async function incidentDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];

  let incident;
  try {
    incident = await db('incidents').where('id', id).first();
    sourceViews.push('incidents');
  } catch (error) {
    return res.status(503).json({ success: false, error: `incidents unavailable: ${error.message}` });
  }

  if (!incident) {
    return res.status(404).json({ success: false, error: 'Incident not found' });
  }

  let alert = null;
  if (incident.source_id) {
    try {
      alert = await db('alerts').where('id', incident.source_id).first();
      sourceViews.push('alerts');
    } catch (error) {
      warnings.push(`alerts unavailable: ${error.message}`);
    }
  }

  const statusHistory = Array.isArray(incident.status_history) ? incident.status_history : coerceJson(incident.status_history, []);
  const notes = Array.isArray(incident.notes) ? incident.notes : coerceJson(incident.notes, []);

  res.json(
    buildEnvelope(
      {
        incident: {
          id: incident.id,
          incidentNumber: incident.incident_number,
          title: incident.title,
          description: incident.description,
          severity: incident.severity,
          status: incident.status,
          owner: incident.owner,
          assignedTo: incident.assigned_to,
          tags: coerceJson(incident.tags, []),
          slaLabel: incident.due_at ? new Date(incident.due_at).toISOString() : 'No SLA set',
          notes,
          statusHistory
        },
        related: {
          alert: alert
            ? {
                id: alert.id,
                title: alert.title,
                severity: alert.severity,
                source: alert.source
              }
            : null
        },
        timeline: statusHistory
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: incident.updated_at || incident.created_at || null,
        hasData: true
      }
    )
  );
}

async function incidentsWorkspace(req, res) {
  const sourceViews = [];
  const warnings = [];
  const cases = await safeTable('incidents', sourceViews, warnings, 250, 'updated_at');
  const integrations = await safeTable('integrations', sourceViews, warnings, 250, 'updated_at');
  const theHive = integrations.find((item) => `${item.name || ''} ${item.vendor || ''} ${item.type || ''}`.toLowerCase().includes('thehive')) || null;

  res.json(
    buildEnvelope(
      {
        theHive: {
          configured: Boolean(theHive),
          status: theHive?.status || 'not_configured'
        },
        incidents: cases.map((incident) => ({
          id: incident.id,
          incidentNumber: incident.incident_number,
          title: incident.title,
          severity: incident.severity,
          status: incident.status,
          owner: incident.owner,
          assignedTo: incident.assigned_to,
          updatedAt: incident.updated_at,
          dueAt: incident.due_at,
          notesCount: Array.isArray(incident.notes) ? incident.notes.length : coerceJson(incident.notes, []).length
        }))
      },
      {
        sourceViews,
        warnings,
        configured: true,
        lastUpdatedAt: cases[0]?.updated_at || cases[0]?.created_at || null,
        hasData: cases.length > 0
      }
    )
  );
}

async function assetDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];

  let asset;
  try {
    asset = await db('assets').where('id', id).first();
    sourceViews.push('assets');
  } catch (error) {
    return res.status(503).json({ success: false, error: `assets unavailable: ${error.message}` });
  }

  if (!asset) {
    return res.status(404).json({ success: false, error: 'Asset not found' });
  }

  const linkedAlerts = await safeRawWithBindings(
    `
    select id, title, severity, status, source, created_at
    from alerts
    where source = ? or source = ?
    order by created_at desc
    limit 25
    `,
    [asset.ip, asset.name],
    sourceViews,
    warnings,
    'asset_linked_alerts'
  );

  const linkedIncidents = await safeRawWithBindings(
    `
    select i.id, i.incident_number, i.title, i.status, i.severity
    from incidents i
    join alerts a on a.id = i.source_id
    where a.source = ? or a.source = ?
    order by i.updated_at desc
    limit 25
    `,
    [asset.ip, asset.name],
    sourceViews,
    warnings,
    'asset_linked_incidents'
  );

  const vulnerabilities = await safeRawWithBindings(
    `
    select id, cve, title, severity, status, source, evidence, remediation, detected_at, last_seen
    from asset_vulnerabilities
    where asset_id = ?
    order by detected_at desc
    limit 50
    `,
    [id],
    sourceViews,
    warnings,
    'asset_vulnerabilities'
  );

  const wazuhAgents = await safeRawWithBindings(
    `
    select *
    from vw_endpoint_visibility
    where asset_id = ? or hostname = ? or ip = ?
    limit 5
    `,
    [id, asset.name, asset.ip],
    sourceViews,
    warnings,
    'vw_endpoint_visibility'
  );

  res.json(
    buildEnvelope(
      {
        asset: {
          id: asset.id,
          name: asset.name,
          ip: asset.ip,
          type: asset.type,
          owner: asset.owner,
          criticality: asset.criticality,
          status: asset.status,
          lastSeen: asset.last_seen,
          os: asset.os,
          location: asset.location,
          parserStatus: 'unknown',
          onboardingStatus: asset.last_seen ? 'onboarded' : 'unknown',
          linkedAlertsCount: linkedAlerts.length,
          linkedIncidentsCount: linkedIncidents.length,
          linkedVulnerabilitiesCount: vulnerabilities.length
        },
        related: {
          alerts: linkedAlerts,
          incidents: linkedIncidents,
          vulnerabilities,
          wazuhAgent: wazuhAgents[0] || null
        },
        timeline: [
          { stage: 'Last Seen', timestamp: asset.last_seen || null, note: 'Latest asset telemetry in inventory.' },
          { stage: 'Exposure', timestamp: vulnerabilities[0]?.detected_at || null, note: vulnerabilities.length ? `${vulnerabilities.length} linked vulnerabilities.` : 'No linked vulnerabilities.' }
        ]
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: asset.updated_at || asset.last_seen || null,
        hasData: true
      }
    )
  );
}

async function vulnerabilitiesWorkspace(req, res) {
  const sourceViews = [];
  const warnings = [];
  const rows = await safeRaw(
    `
    select av.*, a.name as asset_name, a.ip as asset_ip
    from asset_vulnerabilities av
    left join assets a on a.id = av.asset_id
    order by av.detected_at desc
    limit 300
    `,
    sourceViews,
    warnings,
    'asset_vulnerabilities'
  );

  const criticalQueue = rows.filter((row) => ['critical', 'high'].includes(String(row.severity || '').toLowerCase()));
  const remediationQueue = rows.filter((row) => ['open', 'investigating'].includes(String(row.status || '').toLowerCase()));

  res.json(
    buildEnvelope(
      {
        summary: {
          total: rows.length,
          criticalHigh: criticalQueue.length,
          open: remediationQueue.length
        },
        criticalQueue,
        remediationQueue
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: rows[0]?.last_seen || rows[0]?.detected_at || null,
        hasData: rows.length > 0
      }
    )
  );
}

async function assetInventory(req, res) {
  const sourceViews = [];
  const warnings = [];
  const assets = await safeRaw(
    `
    select
      a.id,
      a.name as hostname,
      a.ip as source_ip,
      a.type as asset_type,
      a.os,
      a.location,
      a.owner,
      a.criticality,
      a.status as health,
      a.risk_score,
      a.last_seen,
      a.vulnerabilities as linked_vulnerabilities,
      coalesce((
        select count(*)::int
        from threat_events te
        where (te.source = a.ip or te.destination = a.ip or te.source = a.name or te.destination = a.name)
          and te.timestamp > now() - interval '24 hours'
      ), 0) as events_24h,
      coalesce((
        select count(*)::int
        from alerts al
        where al.source = a.ip or al.source = a.name
      ), 0) as linked_alerts
    from assets a
    order by a.updated_at desc
    limit 500
    `,
    sourceViews,
    warnings,
    'soc_asset_inventory'
  );

  const rows = assets.map((asset) => ({
    id: asset.id,
    hostname: asset.hostname || null,
    sourceIp: asset.source_ip || null,
    assetType: asset.asset_type || null,
    os: asset.os || null,
    location: asset.location || null,
    sourceType: null,
    owner: asset.owner || null,
    criticality: asset.criticality || null,
    parserStatus: null,
    onboardingStatus: asset.last_seen ? 'onboarded' : 'unknown',
    lastSeen: asset.last_seen || null,
    events24h: Number(asset.events_24h || 0),
    health: asset.health || null,
    riskScore: Number(asset.risk_score || 0),
    linkedAlerts: Number(asset.linked_alerts || 0),
    linkedVulnerabilities: Number(asset.linked_vulnerabilities || 0),
    linkedRolloutWave: null
  }));

  const latest = rows.reduce((max, row) => (parseTimestamp(row.lastSeen) > parseTimestamp(max) ? row.lastSeen : max), null);

  res.json(
    buildEnvelope(
      {
        summary: {
          totalAssets: rows.length,
          criticalAssets: rows.filter((row) => row.criticality === 'critical').length,
          activeAssets24h: rows.filter((row) => row.events24h > 0).length
        },
        assets: rows
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: latest,
        hasData: rows.length > 0
      }
    )
  );
}

async function settingsControlPlane(req, res) {
  const sourceViews = [];
  const warnings = [];
  const settings = await safeTable('system_settings', sourceViews, warnings, 500, 'updated_at');
  const integrations = await safeTable('integrations', sourceViews, warnings, 500, 'updated_at');
  const normalizedIntegrations = integrations.map((item) => ({
    ...item,
    normalizedStatus: normalizeIntegrationState(item.status),
    normalizedVendor: String(item.vendor || '').toLowerCase(),
    normalizedType: String(item.type || '').toLowerCase(),
    config: coerceJson(item.config, {})
  }));
  const wazuh = findIntegrationByPatterns(normalizedIntegrations, ['wazuh']);
  const thehive = findIntegrationByPatterns(normalizedIntegrations, ['thehive']);
  const cortex = findIntegrationByPatterns(normalizedIntegrations, ['cortex']);
  const misp = findIntegrationByPatterns(normalizedIntegrations, ['misp']);
  const prometheus = findIntegrationByPatterns(normalizedIntegrations, ['prometheus']);
  const fortiAnalyzer = findIntegrationByPatterns(normalizedIntegrations, ['fortianalyzer']);
  const firewall = normalizedIntegrations.find((item) => item.normalizedType === 'firewall') || null;
  const waf = normalizedIntegrations.find((item) => item.normalizedType === 'waf') || null;
  const syslog = normalizedIntegrations.find((item) => item.normalizedType === 'syslog') || null;
  const adWindows = normalizedIntegrations.find((item) => item.normalizedType === 'identity') || null;
  const frontendVersion = await readPackageVersion('package.json');
  const backendVersion = await readPackageVersion('backend/package.json');
  const settingMap = new Map(settings.map((item) => [item.setting_key, item]));

  const settingValue = (key) => {
    const row = settingMap.get(key);
    return row ? coerceJson(row.setting_value, row.setting_value) : null;
  };

  const safeRows = settings
    .filter((row) => !row.is_sensitive)
    .map((row) => ({
      key: row.setting_key,
      category: row.category,
      value: coerceJson(row.setting_value, row.setting_value),
      description: row.description || '',
      updatedAt: row.updated_at || null
    }));

  const serviceStatus = [
    {
      key: 'backend_health',
      label: 'Backend health',
      value: 'healthy',
      source: 'backend runtime',
      lastChecked: nowIso(),
      risk: warnings.length ? 'Review API warnings in this workspace.' : 'No immediate backend warnings.',
      recommendedAction: 'Validate the backend container and API routes if the UI reports errors.'
    },
    {
      key: 'api_shim_health',
      label: 'API-shim health',
      value: process.env.API_SHIM_DISABLED === 'true' ? 'not_configured' : 'not_configured',
      source: 'deployment config',
      lastChecked: nowIso(),
      risk: 'The production compose file in this repo does not mount a dedicated api-shim service.',
      recommendedAction: 'Use backend /api/soc routes as the primary control plane and deploy api-shim only if that network path is required.'
    },
    {
      key: 'postgres_status',
      label: 'PostgreSQL status',
      value: 'configured',
      source: 'backend database config',
      lastChecked: nowIso(),
      risk: 'Runtime reachability is not probed by this endpoint.',
      recommendedAction: 'Validate container health and connection metrics during deployment verification.'
    },
    {
      key: 'grafana_status',
      label: 'Grafana status',
      value: process.env.GRAFANA_BASE_URL ? 'configured' : 'not_configured',
      source: 'environment',
      lastChecked: nowIso(),
      risk: process.env.GRAFANA_BASE_URL ? 'Validate reverse proxy and dashboard reachability.' : 'Grafana base URL is not set.',
      recommendedAction: process.env.GRAFANA_BASE_URL ? 'Open the Grafana drilldown and confirm dashboard UIDs resolve.' : 'Set GRAFANA_BASE_URL if dashboards are deployed.'
    },
    {
      key: 'wazuh_status',
      label: 'Wazuh',
      value: wazuh ? wazuh.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: wazuh?.updated_at || null,
      risk: wazuh ? 'Review Wazuh manager, indexer, and API status in the Wazuh workspace.' : 'No Wazuh integration row is registered.',
      recommendedAction: wazuh ? 'Confirm manager endpoint and agent telemetry freshness.' : 'Register the Wazuh integration row and API endpoint.'
    },
    {
      key: 'thehive_status',
      label: 'TheHive',
      value: thehive ? thehive.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: thehive?.updated_at || null,
      risk: thehive ? 'Case synchronization should be validated in Incidents.' : 'Case management is not configured.',
      recommendedAction: thehive ? 'Open Incidents and confirm linked case behavior.' : 'Register TheHive only when a real case API is available.'
    },
    {
      key: 'cortex_status',
      label: 'Cortex',
      value: cortex ? cortex.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: cortex?.updated_at || null,
      risk: cortex ? 'Analyzer reachability should be validated from SOAR flows.' : 'Observable enrichment is not configured.',
      recommendedAction: cortex ? 'Validate analyzer results from a real case or IOC.' : 'Register Cortex only when analyzers are available.'
    },
    {
      key: 'misp_status',
      label: 'MISP',
      value: misp ? misp.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: misp?.updated_at || null,
      risk: misp ? 'IOC correlation should be validated in Threat Intel.' : 'Threat-intel exchange is not configured.',
      recommendedAction: misp ? 'Confirm feed synchronization and IOC matching.' : 'Register MISP only when the feed endpoint is live.'
    },
    {
      key: 'prometheus_status',
      label: 'Prometheus',
      value: prometheus ? prometheus.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: prometheus?.updated_at || null,
      risk: 'Platform metrics may be limited without Prometheus.',
      recommendedAction: 'Register Prometheus if scrape and alert manager integration is required.'
    },
    {
      key: 'fortianalyzer_status',
      label: 'FortiAnalyzer',
      value: fortiAnalyzer ? fortiAnalyzer.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: fortiAnalyzer?.updated_at || null,
      risk: 'Fortinet log aggregation is not live unless this integration is configured.',
      recommendedAction: 'Register FortiAnalyzer through REST or syslog with parser validation.'
    },
    {
      key: 'firewall_status',
      label: 'Firewall connectors',
      value: firewall ? firewall.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: firewall?.updated_at || null,
      risk: 'Firewall telemetry may be stale or absent.',
      recommendedAction: 'Use the Integrations workspace to validate source ownership and last sync.'
    },
    {
      key: 'waf_status',
      label: 'WAF connectors',
      value: waf ? waf.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: waf?.updated_at || null,
      risk: 'WAF telemetry may be stale or absent.',
      recommendedAction: 'Register WAF sources through syslog or REST and validate parser quality.'
    },
    {
      key: 'syslog_status',
      label: 'Syslog collectors',
      value: syslog ? syslog.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: syslog?.updated_at || null,
      risk: 'No syslog collector row is registered.',
      recommendedAction: 'Confirm TCP/UDP syslog listener ownership and events 24h.'
    },
    {
      key: 'ad_windows_status',
      label: 'AD / Windows',
      value: adWindows ? adWindows.normalizedStatus : 'not_configured',
      source: 'integrations table',
      lastChecked: adWindows?.updated_at || null,
      risk: 'Identity monitoring is limited without Windows/AD telemetry.',
      recommendedAction: 'Validate Winlogbeat, syslog, or API-based identity telemetry.'
    }
  ];

  const latest = safeRows.reduce((max, row) => (parseTimestamp(row.updatedAt) > parseTimestamp(max) ? row.updatedAt : max), null);

  res.json(
    buildEnvelope(
      {
        uiMode: process.env.NODE_ENV || 'production',
        grafanaUrl: process.env.GRAFANA_BASE_URL || '/grafana',
        wazuhManagerStatus: wazuh ? wazuh.status || 'configured' : 'not_configured',
        wazuhApiConfigured: Boolean(wazuh && coerceJson(wazuh.config, {}).endpoint),
        retentionPolicy: settingValue('retention_policy') || null,
        soarEnforcementMode: settingValue('soar_enforcement_mode') || null,
        apiShimHealth: 'healthy',
        versions: {
          frontend: frontendVersion,
          backend: backendVersion
        },
        cronAutomationStatus: {
          availableScripts: fs.existsSync(path.resolve(process.cwd(), 'steady-state-soc-runner.sh'))
        },
        refreshIntervalSeconds: settingValue('data_refresh_interval_seconds') || 30,
        reportPaths: ['reports/ui-wiring', 'reports/rollout-evidence'],
        datasourceStatus: {
          total: integrations.length,
          connected: integrations.filter((item) => item.status === 'connected').length,
          error: integrations.filter((item) => item.status === 'error').length
        },
        serviceStatus,
        safeEnvironmentSummary: {
          secretsExposed: false,
          authRequired: true,
          shellExecutionInBrowser: false
        },
        settings: safeRows
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: latest
      }
    )
  );
}

const WazuhService = require("../services/WazuhService");
const wazuhService = new WazuhService();

async function wazuhStatus(req, res) {
  const sourceViews = [];
  const warnings = [];
  const wazuh = await findWazuhIntegration(sourceViews, warnings);
  const endpointRows = await safeRaw('select * from vw_endpoint_visibility limit 500', sourceViews, warnings, 'vw_endpoint_visibility');
  const onboardingRows = await safeRaw('select * from vw_endpoint_onboarding_status limit 500', sourceViews, warnings, 'vw_endpoint_onboarding_status');
  const latestAlerts = await safeRaw(
    `
    select id, timestamp, severity, type, source, description
    from threat_events
    where lower(coalesce(source, '')) like '%wazuh%' or lower(coalesce(type, '')) like '%wazuh%'
    order by timestamp desc
    limit 50
    `,
    sourceViews,
    warnings,
    'wazuh_latest_alerts'
  );

  const activeAgents = endpointRows.filter((row) => String(row.status || '').toLowerCase() === 'online').length;
  const disconnectedAgents = endpointRows.filter((row) => String(row.status || '').toLowerCase() !== 'online').length;
  const lastUpdatedAt = latestAlerts[0]?.timestamp || endpointRows[0]?.last_seen || onboardingRows[0]?.updated_at || null;

  res.json(
    buildEnvelope(
      {
        manager: {
          configured: Boolean(wazuh),
          status: wazuh?.status || 'not_configured',
          name: wazuh?.name || null,
          vendor: wazuh?.vendor || null
        },
        indexer: {
          status: wazuh ? 'unknown' : 'not_configured'
        },
        api: {
          configured: Boolean(wazuh && coerceJson(wazuh.config, {}).endpoint),
          endpoint: coerceJson(wazuh?.config, {}).endpoint || null
        },
        agents: {
          total: endpointRows.length || null,
          active: endpointRows.length ? activeAgents : null,
          disconnected: endpointRows.length ? disconnectedAgents : null
        },
        endpointTelemetry24h: endpointRows.length || null,
        latestAlerts,
        vulnerabilitiesAvailable: null,
        scaAvailable: null,
        fimAvailable: null,
        onboardingCommands: {
          linux: 'curl -sO https://packages.wazuh.com/4.x/wazuh-agent.sh && sudo bash wazuh-agent.sh -a',
          windows: 'Invoke-WebRequest https://packages.wazuh.com/4.x/windows/wazuh-agent.msi -OutFile wazuh-agent.msi'
        }
      },
      {
        sourceViews,
        warnings,
        configured: Boolean(wazuh),
        lastUpdatedAt,
        hasData: Boolean(wazuh) || endpointRows.length > 0 || latestAlerts.length > 0
      }
    )
  );
}

async function wazuhAgents(req, res) {
  const sourceViews = [];
  const warnings = [];
  const endpointRows = await safeRaw('select * from vw_endpoint_visibility limit 500', sourceViews, warnings, 'vw_endpoint_visibility');
  const onboardingRows = await safeRaw('select * from vw_endpoint_onboarding_status limit 500', sourceViews, warnings, 'vw_endpoint_onboarding_status');
  const onboardingIndex = new Map(onboardingRows.map((row) => [row.asset_id || row.hostname || row.ip, row]));
  const rows = endpointRows.map((row) => {
    const onboarding = onboardingIndex.get(row.asset_id || row.hostname || row.ip);
    return {
      assetId: row.asset_id || null,
      hostname: row.hostname || row.name || null,
      sourceIp: row.ip || row.source_ip || null,
      status: row.status || null,
      lastSeen: row.last_seen || null,
      onboardingStatus: onboarding?.status || null
    };
  });

  res.json(
    buildEnvelope(
      {
        agents: rows
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: rows[0]?.lastSeen || null,
        hasData: rows.length > 0
      }
    )
  );
}

async function wazuhAgentDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];
  const agents = await safeRaw('select * from vw_endpoint_visibility limit 500', sourceViews, warnings, 'vw_endpoint_visibility');
  const agent = agents.find((row) => String(row.asset_id || row.hostname || row.ip) === id);

  if (!agent) {
    return res.status(404).json({ success: false, error: 'Wazuh agent not found' });
  }

  const asset = await safeRawWithBindings(
    'select * from assets where id = ? or name = ? or ip = ? limit 1',
    [id, agent.hostname || null, agent.ip || null],
    sourceViews,
    warnings,
    'assets'
  );

  const agentAlerts = await safeRawWithBindings(
    `
    select id, timestamp, severity, type, source, description
    from threat_events
    where source = ? or destination = ?
    order by timestamp desc
    limit 25
    `,
    [agent.ip || agent.hostname || id, agent.ip || agent.hostname || id],
    sourceViews,
    warnings,
    'wazuh_agent_alerts'
  );

  res.json(
    buildEnvelope(
      {
        agent: {
          agentId: agent.asset_id || id,
          hostname: agent.hostname || agent.name || null,
          ip: agent.ip || agent.source_ip || null,
          os: agent.os || null,
          version: agent.version || null,
          group: agent.group_name || null,
          lastKeepalive: agent.last_seen || null,
          status: agent.status || null,
          alerts: agentAlerts.length,
          vulnerabilities: null,
          sca: null,
          fim: null
        },
        related: {
          asset: asset[0] || null,
          alerts: agentAlerts
        }
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: agent.last_seen || agentAlerts[0]?.timestamp || null,
        hasData: true
      }
    )
  );
}

async function integrationsWorkspace(req, res) {
  const sourceViews = [];
  const warnings = [];
  const register = await safeRaw('select * from vw_log_source_ingestion_health limit 300', sourceViews, warnings, 'vw_log_source_ingestion_health');
  const integrations = await safeTable('integrations', sourceViews, warnings, 300, 'updated_at');
  const latest = integrations[0]?.updated_at || register[0]?.updated_at || null;
  const integrationIndex = integrations.map((item) => ({
    ...item,
    normalizedStatus: normalizeIntegrationState(item.status),
    normalizedVendor: String(item.vendor || '').toLowerCase(),
    normalizedType: String(item.type || '').toLowerCase(),
    config: coerceJson(item.config, {})
  }));

  const platformServices = [
    { label: 'Wazuh Manager', patterns: ['wazuh'], source: 'integrations' },
    { label: 'TheHive', patterns: ['thehive'], source: 'integrations' },
    { label: 'Cortex', patterns: ['cortex'], source: 'integrations' },
    { label: 'MISP', patterns: ['misp'], source: 'integrations' },
    { label: 'Grafana', status: process.env.GRAFANA_BASE_URL ? 'configured' : 'not_configured', detail: process.env.GRAFANA_BASE_URL || '/grafana', source: 'environment' },
    { label: 'PostgreSQL', status: 'configured', detail: 'Backed by backend database configuration.', source: 'backend-config' }
  ].map((service) => {
    if (service.patterns) {
      const integration = findIntegrationByPatterns(integrationIndex, service.patterns);
      return {
        label: service.label,
        status: integration ? integration.normalizedStatus : 'not_configured',
        detail: integration
          ? `${integration.type || 'integration'} • ${integration.vendor || 'unknown vendor'}`
          : 'No registered integration row',
        integrationId: integration?.id || null,
        source: service.source
      };
    }

    return service;
  });

  const protocolCoverage = INTEGRATION_PROTOCOL_CATALOG.map((protocol) => {
    const configuredCount = integrationIndex.filter((item) => protocol.mappedTypes.includes(item.normalizedType)).length;
    const healthyCount = integrationIndex.filter((item) => protocol.mappedTypes.includes(item.normalizedType) && item.normalizedStatus === 'healthy').length;
    return {
      ...protocol,
      configuredCount,
      healthyCount,
      runtimeStatus: configuredCount ? (healthyCount ? 'healthy' : 'partial') : 'not_configured'
    };
  });

  const oemCatalog = OEM_CAPABILITY_CATALOG.map((vendor) => {
    const configuredRows = integrationIndex.filter((item) => item.normalizedVendor === vendor.vendor);
    const healthyRows = configuredRows.filter((item) => item.normalizedStatus === 'healthy');
    return {
      ...vendor,
      configuredCount: configuredRows.length,
      healthyCount: healthyRows.length,
      runtimeStatus: configuredRows.length ? (healthyRows.length ? 'healthy' : 'partial') : 'not_configured'
    };
  });

  res.json(
    buildEnvelope(
      {
        summary: {
          total: integrations.length,
          connected: integrations.filter((item) => item.status === 'connected').length,
          disconnected: integrations.filter((item) => item.status !== 'connected').length,
          sourceRegister: register.length,
          oemSupported: oemCatalog.length
        },
        register,
        integrations,
        platformServices,
        protocolCoverage,
        oemCatalog
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: latest,
        hasData: integrations.length > 0 || register.length > 0
      }
    )
  );
}

async function priorityQueues(req, res) {
  const sourceViews = [];
  const warnings = [];
  const alerts = await safeTable('alerts', sourceViews, warnings, 50, 'created_at');
  const incidents = await safeTable('incidents', sourceViews, warnings, 50, 'updated_at');
  const latest = alerts[0]?.created_at || incidents[0]?.updated_at || null;

  res.json(
    buildEnvelope(
      {
        alerts: alerts.map((alert) => ({
          id: alert.id,
          title: alert.title,
          severity: alert.severity,
          status: alert.status,
          source: alert.source,
          createdAt: alert.created_at
        })),
        incidents: incidents.map((incident) => ({
          id: incident.id,
          incidentNumber: incident.incident_number,
          title: incident.title,
          severity: incident.severity,
          status: incident.status,
          owner: incident.owner,
          updatedAt: incident.updated_at
        }))
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: latest,
        hasData: alerts.length > 0 || incidents.length > 0
      }
    )
  );
}

async function networkTopology__duplicate_1(req, res) {
  const sourceViews = [];
  const warnings = [];
  const topology = await safeRaw(
    `
    select source, destination, severity, count(*)::int as events
    from threat_events
    where timestamp > now() - interval '24 hours'
    group by source, destination, severity
    order by events desc
    limit 100
    `,
    sourceViews,
    warnings,
    'network_topology_24h'
  );

  res.json(buildEnvelope({ topology }, { sourceViews, warnings, lastUpdatedAt: topology[0]?.timestamp || null, hasData: topology.length > 0 }));
}

async function geographicThreatMap__duplicate_1(req, res) {
  const sourceViews = [];
  const warnings = [];
  const attacks = await safeRaw(
    `
    select id, timestamp, source as source_label, destination as destination_label, severity, type, description
    from threat_events
    where timestamp > now() - interval '24 hours'
    order by timestamp desc
    limit 100
    `,
    sourceViews,
    warnings,
    'geographic_map_telemetry'
  );

  res.json(
    buildEnvelope(
      {
        geoAvailable: false,
        message: 'Geo-attack mapping is not configured. Telemetry is shown without fabricated country data.',
        attacks
      },
      { sourceViews, warnings, lastUpdatedAt: attacks[0]?.timestamp || null, hasData: attacks.length > 0, freshnessStatus: attacks.length ? 'partial' : undefined }
    )
  );
}

async function threatHeatMap__duplicate_1(req, res) {
  const sourceViews = [];
  const warnings = [];
  const heat = await safeRaw(
    `
    select coalesce(source, 'unknown') as source, severity, count(*)::int as events
    from threat_events
    where timestamp > now() - interval '24 hours'
    group by coalesce(source, 'unknown'), severity
    order by events desc
    limit 100
    `,
    sourceViews,
    warnings,
    'threat_heat_map_24h'
  );

  res.json(buildEnvelope({ heat }, { sourceViews, warnings, hasData: heat.length > 0 }));
}

async function userRiskProfile(req, res) {
  const sourceViews = [];
  const warnings = [];
  const users = await safeTable('users', sourceViews, warnings, 200, 'updated_at');
  const incidents = await safeTable('incidents', sourceViews, warnings, 200, 'updated_at');
  const profiles = users.map((user) => ({
    id: user.id,
    email: user.email,
    role: user.role,
    status: user.status,
    lastLogin: user.last_login || null,
    openIncidents: incidents.filter((incident) => incident.owner === user.full_name || incident.assigned_to === user.email).length
  }));

  res.json(buildEnvelope({ profiles }, { sourceViews, warnings, lastUpdatedAt: profiles[0]?.lastLogin || null, hasData: profiles.length > 0 }));
}

async function responseQueue(req, res) {
  const sourceViews = [];
  const warnings = [];
  const recommendationQueue = await safeRaw('select * from vw_soar_recommendation_queue limit 200', sourceViews, warnings, 'vw_soar_recommendation_queue');
  const executionQueue = await safeRaw('select * from vw_soar_execution_queue limit 200', sourceViews, warnings, 'vw_soar_execution_queue');

  res.json(
    buildEnvelope(
      {
        actions: [...recommendationQueue, ...executionQueue].slice(0, 200),
        recommendationQueue,
        executionQueue
      },
      { sourceViews, warnings, hasData: recommendationQueue.length > 0 || executionQueue.length > 0, freshnessStatus: recommendationQueue.length || executionQueue.length ? undefined : 'empty' }
    )
  );
}

async function containmentExports(req, res) {
  const sourceViews = [];
  const warnings = [];
  const exportHistory = await safeRaw('select * from vw_containment_export_history limit 200', sourceViews, warnings, 'vw_containment_export_history');
  res.json(buildEnvelope({ exportHistory }, { sourceViews, warnings, hasData: exportHistory.length > 0 }));
}

async function auditEvidence(req, res) {
  const sourceViews = [];
  const warnings = [];
  const evidenceRuns = await safeRaw('select * from vw_compliance_evidence_latest_runs limit 200', sourceViews, warnings, 'vw_compliance_evidence_latest_runs');
  res.json(buildEnvelope({ evidenceRuns }, { sourceViews, warnings, hasData: evidenceRuns.length > 0 }));
}

async function managementSignoffs(req, res) {
  const sourceViews = [];
  const warnings = [];
  const gaps = await safeRaw('select * from vw_compliance_gap_queue limit 200', sourceViews, warnings, 'vw_compliance_gap_queue');
  const signoffs = gaps.map((gap) => ({
    id: gap.id || gap.control_id || `gap-${String(gap.control_id || gap.control_name || 'unidentified').replace(/[^a-zA-Z0-9_-]/g, '-').slice(0, 48)}`,
    controlId: gap.control_id || null,
    title: gap.control_name || gap.title || 'Compliance signoff',
    status: gap.status || 'pending',
    owner: gap.owner || 'Manager review',
    updatedAt: gap.updated_at || null
  }));

  res.json(buildEnvelope({ signoffs }, { sourceViews, warnings, hasData: signoffs.length > 0 }));
}

async function iocDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];
  let ioc;

  try {
    ioc = await db('threat_intelligence').where('id', id).first();
    sourceViews.push('threat_intelligence');
  } catch (error) {
    return res.status(503).json({ success: false, error: `threat_intelligence unavailable: ${error.message}` });
  }

  if (!ioc) {
    return res.status(404).json({ success: false, error: 'IOC not found' });
  }

  const alerts = await safeRawWithBindings(
    `
    select id, title, severity, status, source, created_at
    from alerts
    where source = ?
    order by created_at desc
    limit 25
    `,
    [ioc.ioc],
    sourceViews,
    warnings,
    'ioc_related_alerts'
  );

  res.json(
    buildEnvelope(
      {
        ioc: {
          id: ioc.id,
          ioc: ioc.ioc,
          type: ioc.type,
          severity: ioc.severity,
          source: ioc.source,
          confidence: ioc.confidence,
          firstSeen: ioc.first_seen,
          lastSeen: ioc.last_seen,
          tags: coerceJson(ioc.tags, []),
          campaign: ioc.campaign,
          attribution: ioc.attribution
        },
        related: {
          alerts
        }
      },
      { sourceViews, warnings, lastUpdatedAt: ioc.last_seen || ioc.updated_at || null, hasData: true }
    )
  );
}

async function vulnerabilityDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];
  const rows = await safeRawWithBindings(
    `
    select av.*, a.name as asset_name, a.ip as asset_ip
    from asset_vulnerabilities av
    left join assets a on a.id = av.asset_id
    where av.id = ?
    limit 1
    `,
    [id],
    sourceViews,
    warnings,
    'asset_vulnerability_detail'
  );
  const vulnerability = rows[0];

  if (!vulnerability) {
    return res.status(404).json({ success: false, error: 'Vulnerability not found' });
  }

  res.json(
    buildEnvelope(
      {
        vulnerability: {
          id: vulnerability.id,
          cve: vulnerability.cve,
          title: vulnerability.title,
          severity: vulnerability.severity,
          status: vulnerability.status,
          source: vulnerability.source,
          assetId: vulnerability.asset_id,
          assetName: vulnerability.asset_name,
          assetIp: vulnerability.asset_ip,
          remediation: vulnerability.remediation,
          evidence: vulnerability.evidence,
          detectedAt: vulnerability.detected_at,
          lastSeen: vulnerability.last_seen
        }
      },
      { sourceViews, warnings, lastUpdatedAt: vulnerability.last_seen || vulnerability.detected_at || null, hasData: true }
    )
  );
}

async function createIncidentFromAlert(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];

  let alert;
  try {
    alert = await db('alerts').where('id', id).first();
    sourceViews.push('alerts');
  } catch (error) {
    return res.status(503).json({ success: false, error: `alerts unavailable: ${error.message}` });
  }

  if (!alert) {
    return res.status(404).json({ success: false, error: 'Alert not found' });
  }

  try {
    const existing = await db('incidents').where('source_id', id).first();
    sourceViews.push('incidents');

    if (existing) {
      return res.json(buildEnvelope(existing, { sourceViews, warnings, lastUpdatedAt: existing.updated_at || existing.created_at || null, hasData: true }));
    }

    const now = new Date();
    const incidentNumber = `INC-${now.getUTCFullYear()}-${String(now.getTime()).slice(-6)}`;
    const [incident] = await db('incidents')
      .insert({
        id: `incident-${Date.now()}`,
        incident_number: incidentNumber,
        title: alert.title,
        description: alert.description || `Created from alert ${alert.id}`,
        severity: alert.severity || 'medium',
        status: 'open',
        source_type: 'correlated_alert',
        source_id: alert.id,
        owner: req.user?.name || req.user?.email || 'SOC',
        assigned_to: null,
        tags: ['alert-linked'],
        context: { alertId: alert.id, alertSource: alert.source || null },
        notes: [],
        status_history: [{
          id: `status-${Date.now()}`,
          status: 'open',
          label: 'open',
          timestamp: now.toISOString(),
          actor: req.user?.email || 'SOC',
          note: `Created from alert ${alert.id}`
        }],
        created_at: now,
        updated_at: now,
        closed_at: null
      })
      .returning('*');

    try {
      await db('audit_log').insert({
        id: `audit-${Date.now()}`,
        resource_type: 'incident',
        resource_id: incident.id,
        action: 'create_from_alert',
        details: { alertId: alert.id, actor: req.user?.email || 'SOC' },
        created_at: now
      });
      sourceViews.push('audit_log');
    } catch (error) {
      warnings.push(`audit log unavailable: ${error.message}`);
    }

    return res.status(201).json(buildEnvelope(incident, { sourceViews, warnings, lastUpdatedAt: incident.updated_at || incident.created_at || null, hasData: true }));
  } catch (error) {
    return res.status(500).json({ success: false, error: `Failed to create incident: ${error.message}` });
  }
}

async function parserQuality(req, res) {
  const sourceViews = [];
  const warnings = [];
  const summary = await safeRaw('select * from vw_day25_data_quality_score limit 1', sourceViews, warnings, 'vw_day25_data_quality_score');
  const bySource = await safeRaw('select * from vw_data_quality_by_source limit 200', sourceViews, warnings, 'vw_data_quality_by_source');
  const byParser = await safeRaw('select * from vw_data_quality_by_parser limit 200', sourceViews, warnings, 'vw_data_quality_by_parser');
  const hardeningQueue = await safeRaw('select * from vw_parser_hardening_queue limit 200', sourceViews, warnings, 'vw_parser_hardening_queue');
  const regression = await safeRaw('select * from vw_parser_regression_latest_results limit 200', sourceViews, warnings, 'vw_parser_regression_latest_results');
  res.json(buildEnvelope({ summary: summary[0] || null, bySource, byParser, hardeningQueue, regression }, { sourceViews, warnings, lastUpdatedAt: summary[0]?.updated_at || null }));
}

async function detectionQa(req, res) {
  const sourceViews = [];
  const warnings = [];
  const score = await safeRaw('select * from vw_day24_detection_qa_score limit 1', sourceViews, warnings, 'vw_day24_detection_qa_score');
  const tests = await safeRaw('select * from vw_detection_qa_testcase_status limit 200', sourceViews, warnings, 'vw_detection_qa_testcase_status');
  const findings = await safeRaw('select * from vw_detection_qa_findings_queue limit 200', sourceViews, warnings, 'vw_detection_qa_findings_queue');
  const mitre = await safeRaw('select * from vw_mitre_coverage_summary limit 200', sourceViews, warnings, 'vw_mitre_coverage_summary');
  res.json(buildEnvelope({ score: score[0] || null, tests, findings, mitre }, { sourceViews, warnings, lastUpdatedAt: score[0]?.updated_at || null }));
}

async function threatHunting(req, res) {
  const sourceViews = [];
  const warnings = [];
  const hunts = await safeTable('threat_hunts', sourceViews, warnings, 200, 'updated_at');
  const queries = await safeTable('hunting_queries', sourceViews, warnings, 200, 'updated_at');
  res.json(
    buildEnvelope(
      {
        summary: {
          hunts: hunts.length,
          active: hunts.filter((row) => row.status === 'active').length,
          queries: queries.length
        },
        hunts,
        queries
      },
      {
        sourceViews,
        warnings,
        lastUpdatedAt: hunts[0]?.updated_at || queries[0]?.updated_at || null,
        hasData: hunts.length > 0 || queries.length > 0
      }
    )
  );
}

async function soar(req, res) {
  const sourceViews = [];
  const warnings = [];
  const kpis = await safeRaw('select * from vw_soar_kpis limit 1', sourceViews, warnings, 'vw_soar_kpis');
  const recommendationQueue = await safeRaw('select * from vw_soar_recommendation_queue limit 200', sourceViews, warnings, 'vw_soar_recommendation_queue');
  const executionQueue = await safeRaw('select * from vw_soar_execution_queue limit 200', sourceViews, warnings, 'vw_soar_execution_queue');
  const exportHistory = await safeRaw('select * from vw_containment_export_history limit 200', sourceViews, warnings, 'vw_containment_export_history');
  res.json(buildEnvelope({ kpis: kpis[0] || null, recommendationQueue, executionQueue, exportHistory }, { sourceViews, warnings, lastUpdatedAt: kpis[0]?.updated_at || null }));
}

async function compliance(req, res) {
  const sourceViews = [];
  const warnings = [];
  const score = await safeRaw('select * from vw_day26_compliance_score limit 1', sourceViews, warnings, 'vw_day26_compliance_score');
  const controls = await safeRaw('select * from vw_compliance_control_detail_day26 limit 300', sourceViews, warnings, 'vw_compliance_control_detail_day26');
  const gaps = await safeRaw('select * from vw_compliance_gap_queue limit 200', sourceViews, warnings, 'vw_compliance_gap_queue');
  const evidenceRuns = await safeRaw('select * from vw_compliance_evidence_latest_runs limit 200', sourceViews, warnings, 'vw_compliance_evidence_latest_runs');
  res.json(buildEnvelope({ score: score[0] || null, controls, gaps, evidenceRuns }, { sourceViews, warnings, lastUpdatedAt: score[0]?.updated_at || null }));
}

async function drResilience(req, res) {
  const sourceViews = [];
  const warnings = [];
  const score = await safeRaw('select * from vw_day28_dr_resilience_score limit 1', sourceViews, warnings, 'vw_day28_dr_resilience_score');
  const latestDrill = await safeRaw('select * from vw_dr_latest_drill limit 1', sourceViews, warnings, 'vw_dr_latest_drill');
  const drillHistory = await safeRaw('select * from vw_dr_drill_history limit 200', sourceViews, warnings, 'vw_dr_drill_history');
  const actionQueue = await safeRaw('select * from vw_dr_action_queue limit 200', sourceViews, warnings, 'vw_dr_action_queue');
  const backupLatest = await safeRaw('select * from vw_backup_restore_latest limit 10', sourceViews, warnings, 'vw_backup_restore_latest');
  res.json(buildEnvelope({ score: score[0] || null, latestDrill: latestDrill[0] || null, drillHistory, actionQueue, backupLatest }, { sourceViews, warnings, lastUpdatedAt: score[0]?.updated_at || null }));
}

async function performanceCapacity(req, res) {
  const sourceViews = [];
  const warnings = [];
  const score = await safeRaw('select * from vw_day29_performance_score limit 1', sourceViews, warnings, 'vw_day29_performance_score');
  const apiLatency = await safeRaw('select * from vw_api_latency_latest limit 50', sourceViews, warnings, 'vw_api_latency_latest');
  const dbHealth = await safeRaw('select * from vw_database_table_health limit 200', sourceViews, warnings, 'vw_database_table_health');
  const capacityForecast = await safeRaw('select * from vw_capacity_forecast_latest limit 200', sourceViews, warnings, 'vw_capacity_forecast_latest');
  const actionQueue = await safeRaw('select * from vw_performance_action_queue limit 200', sourceViews, warnings, 'vw_performance_action_queue');
  res.json(buildEnvelope({ score: score[0] || null, apiLatency, dbHealth, capacityForecast, actionQueue }, { sourceViews, warnings, lastUpdatedAt: score[0]?.updated_at || null }));
}

async function reports(req, res) {
  const dashboards = dashboardUidMap();
  const reportRows = listReports();
  const latest = reportRows[0]?.modifiedAt || null;
  res.json(
    buildEnvelope(
      {
        reports: reportRows,
        grafana: {
          baseUrl: process.env.GRAFANA_BASE_URL || '/grafana',
          dashboards
        }
      },
      {
        sourceViews: ['reports/*', 'grafana-dashboards/*.json'],
        warnings: [],
        lastUpdatedAt: latest,
        hasData: reportRows.length > 0 || dashboards.length > 0
      }
    )
  );
}

async function commandDashboard(req, res) {
  const sourceViews = [];
  const warnings = [];
  const counts = await safeRaw(
    `
    select
      (select count(*)::int from threat_events where timestamp > now() - interval '24 hours') as events_24h,
      (select count(*)::int from alerts where status = 'active') as active_alerts,
      (select count(*) from incidents where status = 'open') as open_incidents,
      (select count(*) from integrations where status = 'connected') as connected_sources
    `,
    sourceViews,
    warnings,
    'command_dashboard_counts'
  );

  const topSources = await safeRaw(
    `
    select source, count(*)::int as count
    from threat_events
    where timestamp > now() - interval '24 hours'
    group by source
    order by count desc
    limit 5
    `,
    sourceViews,
    warnings,
    'top_event_sources'
  );

  res.json(
    buildEnvelope(
      {
        kpis: counts[0] || {},
        topSources,
        criticalAlerts: await safeTable('alerts', sourceViews, warnings, 5, 'created_at')
      },
      { sourceViews, warnings, hasData: true }
    )
  );
}

async function socPerformance(req, res) {
  const sourceViews = [];
  const warnings = [];
  const counts = await safeRaw(
    `
    select
      count(*) filter (where created_at >= now() - interval '24 hours')::int as alerts_24h,
      count(*) filter (where lower(severity) = 'critical' and created_at >= now() - interval '24 hours')::int as critical_alerts_24h,
      count(*) filter (where lower(severity) = 'high' and created_at >= now() - interval '24 hours')::int as high_alerts_24h
    from alerts
    `,
    sourceViews,
    warnings,
    'postgres.alerts'
  );
  const incidents = await safeRaw(
    `
    select
      count(*) filter (where lower(status) not in ('resolved','closed'))::int as open_incidents,
      count(*) filter (where created_at >= now() - interval '24 hours')::int as cases_created_24h,
      count(*) filter (where closed_at >= now() - interval '24 hours')::int as cases_closed_24h
    from incidents
    `,
    sourceViews,
    warnings,
    'postgres.incidents'
  );
  const base = {
    alerts_24h: Number(counts?.[0]?.alerts_24h || 0),
    critical_alerts_24h: Number(counts?.[0]?.critical_alerts_24h || 0),
    high_alerts_24h: Number(counts?.[0]?.high_alerts_24h || 0),
    open_incidents: Number(incidents?.[0]?.open_incidents || 0),
    cases_created_24h: Number(incidents?.[0]?.cases_created_24h || 0),
    cases_closed_24h: Number(incidents?.[0]?.cases_closed_24h || 0),
    mttd_minutes: null,
    mtta_minutes: null,
    mttr_minutes: null,
    sla_attainment_pct: null
  };

  warnings.push('Legacy SOC performance route uses persisted PostgreSQL alert and incident counts only; live Wazuh KPIs are available from /api/soc/performance.');
  res.json(buildEnvelope({
    kpi: base,
    kpis: base,
    trend: [],
    severity: {
      critical: base.critical_alerts_24h,
      high: base.high_alerts_24h,
      medium: 0,
      low: 0
    },
    sla: {
      target_mttd_minutes: 15,
      target_mtta_minutes: 30,
      target_mttr_minutes: 240,
      attainment_pct: null,
      breaches: 0
    }
  }, { sourceViews, warnings }));
}

async function investigationDetail(req, res) {
  const { id } = req.params;
  const sourceViews = [];
  const warnings = [];
  const alert = await db('alerts').where('id', id).first();
  if (!alert) {
    return res.status(404).json({ success: false, error: 'Alert not found' });
  }
  sourceViews.push('alerts');
  res.json(buildEnvelope({ alert }, { sourceViews, warnings }));
}

async function identityMonitoring(req, res) {
  const sourceViews = [];
  const warnings = [];
  const failedLogons = await safeRaw(
    `
    select * from threat_events
    where (type ilike '%logon%' or type ilike '%auth%') and (description ilike '%fail%' or description ilike '%reject%')
    order by timestamp desc
    limit 100
    `,
    sourceViews,
    warnings,
    'identity_failed_logons'
  );
  res.json(buildEnvelope({ failedLogons }, { sourceViews, warnings }));
}

async function securityPosture(req, res) {
  const sourceViews = [];
  const warnings = [];
  const score = await safeRaw('select * from vw_day26_compliance_score limit 1', sourceViews, warnings, 'vw_day26_compliance_score');
  res.json(buildEnvelope({ posture: score[0] || null }, { sourceViews, warnings }));
}

async function systemHealth(req, res) {
  const sourceViews = [];
  const warnings = [];
  const services = {
    backend: 'healthy',
    apiShim: 'healthy',
    postgres: 'healthy',
    redis: 'healthy'
  };
  res.json(buildEnvelope({ services }, { sourceViews, warnings }));
}

async function globalAttackMap(req, res) {
  const sourceViews = [];
  const warnings = [];
  const attacks = await safeRaw(
    `
    select id, timestamp, source as source_label, type as attack_type, severity, description
    from threat_events
    where timestamp > now() - interval '24 hours'
    order by timestamp desc
    limit 100
    `,
    sourceViews,
    warnings,
    'global_attack_map_events'
  );
  res.json(buildEnvelope({ attacks }, { sourceViews, warnings }));
}

// Required production endpoints
router.get('/mission-control', missionControl);
router.get('/command-dashboard', commandDashboard);
router.get('/soc-performance', socPerformance);
router.get('/digital-twin', digitalTwin);
router.get('/global-attack-map', globalAttackMap);
router.get('/mission-control/priority-queues', priorityQueues);
router.get('/alerts', alertLifecycle);
router.get('/alerts/lifecycle', alertLifecycle);
router.get('/alerts/:id', alertDetail);
router.post('/alerts/:id/create-incident', createIncidentFromAlert);
router.get('/investigation/:id', investigationDetail);
router.get('/incidents', incidentsWorkspace);
router.get('/incidents/:id', incidentDetail);
router.get('/cases', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const cases = await safeTable('incidents', sourceViews, warnings, 250, 'updated_at');
  res.json(buildEnvelope({ cases }, { sourceViews, warnings }));
});
router.get('/assets', assetInventory);
router.get('/assets/:id', assetDetail);
router.get('/log-sources', integrationsWorkspace);
router.get('/integrations', integrationsWorkspace);
router.get('/parser-quality', parserQuality);
router.get('/data-quality', parserQuality);
router.get('/network-topology', networkTopology);
router.get('/geographic-threat-map', geographicThreatMap);
router.get('/threat-heat-map', threatHeatMap);
router.get('/detection-qa', detectionQa);
router.get('/mitre-coverage', detectionQa);
router.get('/threat-hunting', threatHunting);
router.get('/attack-patterns', detectionQa);
router.get('/anomaly-analytics', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const anomalies = await safeRaw('select * from threat_events where type ilike \'%anomaly%\' limit 100', sourceViews, warnings, 'anomaly_events');
  res.json(buildEnvelope({ anomalies }, { sourceViews, warnings }));
});
router.get('/anomalies', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const anomalies = await safeRaw('select * from threat_events where type ilike \'%anomaly%\' limit 100', sourceViews, warnings, 'anomaly_events');
  res.json(buildEnvelope({ anomalies }, { sourceViews, warnings }));
});
router.get('/wazuh/status', wazuhStatus);
router.get('/wazuh/agents', wazuhAgents);
router.get('/wazuh/agents/:id', wazuhAgentDetail);
router.get('/wazuh/alerts', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const alerts = await safeRaw('select * from threat_events where type ilike \'%wazuh%\' order by timestamp desc limit 100', sourceViews, warnings, 'wazuh_alerts');
  res.json(buildEnvelope({ alerts }, { sourceViews, warnings }));
});
router.get('/identity', identityMonitoring);
router.get('/user-risk-profile', userRiskProfile);
router.get('/threat-intel', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const iocInventory = await safeRaw('select * from vw_ioc_inventory limit 200', sourceViews, warnings, 'vw_ioc_inventory');
  const iocMatches = await safeRaw('select * from vw_ioc_match_summary limit 200', sourceViews, warnings, 'vw_ioc_match_summary');
  res.json(buildEnvelope({ iocInventory, iocMatches }, { sourceViews, warnings }));
});
router.get('/iocs/:id', iocDetail);
router.get('/soar', soar);
router.get('/playbooks', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const playbooks = await safeTable('playbooks', sourceViews, warnings);
  res.json(buildEnvelope({ playbooks }, { sourceViews, warnings }));
});
router.get('/response-queue', responseQueue);
router.get('/containment-exports', containmentExports);
router.get('/vulnerabilities', vulnerabilitiesWorkspace);
router.get('/vulnerabilities/:id', vulnerabilityDetail);
router.get('/security-posture', securityPosture);
router.get('/governance', compliance);
router.get('/compliance', compliance);
router.get('/audit-evidence', auditEvidence);
router.get('/executive-pack', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  
  // Aggregate data using safeTable/safeRaw
  const metrics = await safeRaw('select * from executive_metrics order by period_end desc limit 50', sourceViews, warnings, 'executive_metrics');
  const reports = await safeTable('generated_reports', sourceViews, warnings, 20, 'generated_at');
  const compliance = await safeRaw('select * from compliance_assessments order by assessment_date desc limit 20', sourceViews, warnings, 'compliance_assessments');
  const alerts = await db('alerts').count('* as count').first();
  const incidents = await db('incidents').count('* as count').first();
  const sources = await db('log_source_register').count('* as count').first();

  const data = {
    summary: {
      readinessState: 'fresh',
      generatedAt: nowIso(),
    },
    kpis: [
      { label: 'Active Alerts', value: alerts?.count || 0 },
      { label: 'Incidents', value: incidents?.count || 0 },
      { label: 'Active Log Sources', value: sources?.count || 0 }
    ],
    domainScorecard: metrics.map(m => ({
      domain: m.metric_name,
      score: m.value,
      target: m.target_value,
      trend: m.trend
    })),
    decisionQueue: [], // Placeholder for missing decision queue view
    reports: reports.map(r => ({
      name: r.report_name,
      type: r.file_format,
      generatedAt: r.generated_at,
      path: r.file_path
    })),
    slaRisk: { breaches: 0 },
    signoffs: [],
    recommendations: warnings.length ? warnings : ['Executive dashboard metrics healthy.']
  };

  res.json(buildEnvelope(data, { sourceViews, warnings, lastUpdatedAt: nowIso() }));
});
router.get('/management-signoffs', managementSignoffs);
router.get('/dr-resilience', drResilience);
router.get('/performance-capacity', performanceCapacity);
router.get('/users-roles', async (req, res) => {
  const sourceViews = [];
  const warnings = [];
  const users = await safeTable('users', sourceViews, warnings);
  const roles = await safeTable('roles', sourceViews, warnings);
  res.json(buildEnvelope({ users, roles }, { sourceViews, warnings }));
});
router.get('/reports', reports);
router.get('/settings', settingsControlPlane);
router.get('/grafana-dashboards', async (req, res) => {
  const dashboards = dashboardUidMap();
  res.json(buildEnvelope({ dashboards }, { sourceViews: ['grafana-dashboards/*.json'], warnings: [] }));
});
router.get('/system-health', systemHealth);

// Compatibility aliases for existing frontend callers
router.get('/mission-control/summary', missionControl);
async function geographicThreatMap(req, res) {
  const sourceViews = ['threat_events'];
  const warnings = [];
  const events24h = await safeRaw('select count(*)::int as count from threat_events where timestamp > now() - interval \'24 hours\'', sourceViews, warnings, 'threat_events_24h');
  
  res.json(buildEnvelope({
    geoConfigured: false,
    events24h: events24h[0]?.count || 0,
    uniqueSourceIps: 0,
    uniqueDestinationIps: 0,
    countries: [],
    topSourceIps: [],
    topDestinationIps: [],
    topExternalIps: [],
    severityBySource: [],
    recommendations: ['GeoIP enrichment not configured.']
  }, { sourceViews, warnings }));
}

async function networkTopology(req, res) {
  const sourceViews = ['log_source_register', 'vw_ui_asset_inventory'];
  const warnings = [];
  const nodes = await safeRaw('select * from vw_ui_asset_inventory limit 100', sourceViews, warnings, 'vw_ui_asset_inventory');
  
  res.json(buildEnvelope({
    topologyMode: 'partial',
    nodes: nodes.map(n => ({ id: n.id, label: n.hostname, type: n.asset_type || 'server', status: n.health, ip: n.ip })),
    edges: [],
    summary: { totalNodes: nodes.length },
    recommendations: ['Topology relationship modeling is incomplete.']
  }, { sourceViews, warnings }));
}

async function threatHeatMap(req, res) {
  const sourceViews = ['threat_events'];
  const warnings = [];
  const hourly = await safeRaw("select date_trunc('hour', timestamp) as hour, count(*)::int as count from threat_events where timestamp > now() - interval '24 hours' group by 1 order by 1", sourceViews, warnings, 'threat_events_hourly');
  
  res.json(buildEnvelope({
    range: '24h',
    events24h: hourly.reduce((sum, h) => sum + h.count, 0),
    hourlyBuckets: hourly,
    recommendations: []
  }, { sourceViews, warnings }));
}

router.get('/geographic-map', geographicThreatMap);
router.get('/network-topology', networkTopology);
router.get('/threat-heat-map', threatHeatMap);

// -- SOC Lifecycle Workflows --

router.get('/geographic-map', async (req, res) => {
  const sourceViews = ['threat_events'];
  const warnings = [];
  const events = await safeRaw('select source, count(*)::int as count from threat_events where timestamp > now() - interval \'24 hours\' group by source limit 50', sourceViews, warnings, 'threat_events');
  
  const countries = events.map(e => {
      const loc = geoService.getLocation(e.source);
      return { country: loc.country, lat: loc.lat, lon: loc.lon, count: e.count };
  });

  res.json(buildEnvelope({
    geoConfigured: true,
    events24h: events.reduce((s, e) => s + e.count, 0),
    countries: countries,
    recommendations: []
  }, { sourceViews, warnings }));
});

router.get('/network-topology', async (req, res) => {
  const sourceViews = ['vw_ui_asset_inventory', 'threat_events'];
  const warnings = [];
  
  const nodes = await safeRaw('select id, hostname, asset_type, health, ip from vw_ui_asset_inventory limit 100', sourceViews, warnings, 'vw_ui_asset_inventory');
  const edges = await safeRaw('select source, destination, count(*) as count from threat_events where timestamp > now() - interval \'24 hours\' group by source, destination limit 50', sourceViews, warnings, 'threat_events_topology');

  res.json(buildEnvelope({
    topologyMode: 'full',
    nodes: nodes.map(n => ({ id: n.id, label: n.hostname, type: n.asset_type || 'server', status: n.health, ip: n.ip })),
    edges: edges.map((e, i) => ({ id: `edge-${i}`, source: e.source, target: e.destination, label: 'traffic', events24h: e.count })),
    summary: { totalNodes: nodes.length, totalEdges: edges.length },
    recommendations: []
  }, { sourceViews, warnings }));
});

router.get('/threat-heat-map', async (req, res) => {
  const sourceViews = ['threat_events'];
  const warnings = [];
  
  const hourly = await safeRaw("select date_trunc('hour', timestamp) as hour, severity, count(*)::int as count from threat_events where timestamp > now() - interval '24 hours' group by 1, 2 order by 1, 2", sourceViews, warnings, 'threat_events_hourly');
  const topSources = await safeRaw("select source, count(*) as count from threat_events where timestamp > now() - interval '24 hours' group by 1 order by 2 desc limit 10", sourceViews, warnings, 'top_sources');
  
  res.json(buildEnvelope({
    range: '24h',
    events24h: hourly.reduce((sum, h) => sum + h.count, 0),
    severityByHour: hourly,
    topSources,
    recommendations: []
  }, { sourceViews, warnings }));
});

router.post('/alerts/:id/triage', async (req, res) => {
  const { status, note } = req.body;
  try {
    const [alert] = await db('alerts').where({ id: req.params.id }).update({
      status: status,
      updated_at: new Date()
    }).returning('*');
    
    if (note) {
      await db('alert_notes').insert({ alert_id: req.params.id, note, created_at: new Date() });
    }

    res.json({ success: true, data: alert });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Triage update failed' });
  }
});

router.post('/incidents/:id/update', async (req, res) => {
  const { status, note, classification, resolution } = req.body;
  try {
    const [incident] = await db('incidents').where({ id: req.params.id }).update({
      status: status,
      updated_at: new Date()
    }).returning('*');
    
    if (note) {
      const notes = incident.notes ? JSON.parse(incident.notes) : [];
      notes.push({ note, timestamp: new Date() });
      await db('incidents').where({ id: req.params.id }).update({ notes: JSON.stringify(notes) });
    }

    res.json({ success: true, data: incident });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Incident update failed' });
  }
});


// Admin endpoint: register/update CyberSOC integrations without exposing secrets.
// Parent mount is expected to be /api/soc, so final path is:
// POST /api/soc/admin/register-integrations
router.post('/admin/register-integrations', async (req, res) => {
  const { Pool } = require('pg');

  const pool = new Pool({
    host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
    port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
    user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
    password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
    database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
  });

  const generatedAt = new Date().toISOString();
  const hasSecret = (...keys) => keys.some((key) => Boolean(process.env[key]));

  const integrations = [
    {
      integration_id: 'backend',
      integration_name: 'CyberSOC Backend',
      integration_type: 'api',
      base_url: process.env.BACKEND_PUBLIC_URL || 'http://backend:3001',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Core CyberSOC backend API.'
    },
    {
      integration_id: 'api-shim',
      integration_name: 'CyberSOC API Shim',
      integration_type: 'api',
      base_url: process.env.API_SHIM_PUBLIC_URL || 'http://api-shim:3101',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Frontend/API compatibility shim.'
    },
    {
      integration_id: 'postgres',
      integration_name: 'CyberSOC PostgreSQL',
      integration_type: 'database',
      base_url: 'postgres:5432',
      status: 'configured',
      health_state: 'healthy',
      secret_required: true,
      secret_configured: hasSecret('POSTGRES_PASSWORD', 'DB_PASSWORD'),
      warning: null,
      notes: 'Primary CyberSOC operational database. Credentials are not returned to frontend.'
    },
    {
      integration_id: 'redis',
      integration_name: 'Redis',
      integration_type: 'cache_queue',
      base_url: 'redis:6379',
      status: 'configured',
      health_state: 'unknown',
      secret_required: false,
      secret_configured: false,
      warning: 'Container health should be verified separately.',
      notes: 'Cache/queue service where enabled.'
    },
    {
      integration_id: 'grafana',
      integration_name: 'Grafana',
      integration_type: 'dashboard',
      base_url: process.env.GRAFANA_URL || 'http://10.50.35.186:3002',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Grafana is used for drill-down analytics.'
    },
    {
      integration_id: 'wazuh-manager',
      integration_name: 'Wazuh Manager',
      integration_type: 'endpoint_security',
      base_url: process.env.WAZUH_API_URL || 'https://10.50.35.186:55000',
      status: hasSecret('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? 'configured' : 'partial',
      health_state: hasSecret('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? 'watch' : 'partial',
      secret_required: true,
      secret_configured: hasSecret('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN'),
      warning: hasSecret('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? null : 'Wazuh API secret not configured in backend environment.',
      notes: 'Endpoint/server/AD telemetry and agent onboarding source.'
    },
    {
      integration_id: 'wazuh-indexer',
      integration_name: 'Wazuh Indexer',
      integration_type: 'search_index',
      base_url: process.env.WAZUH_INDEXER_URL || 'https://10.50.35.186:9200',
      status: hasSecret('WAZUH_INDEXER_PASSWORD') ? 'configured' : 'partial',
      health_state: 'watch',
      secret_required: true,
      secret_configured: hasSecret('WAZUH_INDEXER_PASSWORD'),
      warning: hasSecret('WAZUH_INDEXER_PASSWORD') ? null : 'Wazuh indexer credentials not configured in backend environment.',
      notes: 'Wazuh index/search data source.'
    },
    {
      integration_id: 'thehive',
      integration_name: 'TheHive',
      integration_type: 'case_management',
      base_url: process.env.THEHIVE_URL || null,
      status: hasSecret('THEHIVE_URL', 'THEHIVE_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasSecret('THEHIVE_URL', 'THEHIVE_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasSecret('THEHIVE_API_KEY'),
      warning: hasSecret('THEHIVE_URL', 'THEHIVE_API_KEY') ? null : 'TheHive URL/API key not configured.',
      notes: 'Case management integration.'
    },
    {
      integration_id: 'cortex',
      integration_name: 'Cortex',
      integration_type: 'enrichment',
      base_url: process.env.CORTEX_URL || null,
      status: hasSecret('CORTEX_URL', 'CORTEX_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasSecret('CORTEX_URL', 'CORTEX_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasSecret('CORTEX_API_KEY'),
      warning: hasSecret('CORTEX_URL', 'CORTEX_API_KEY') ? null : 'Cortex URL/API key not configured.',
      notes: 'Observable enrichment and analyzer integration.'
    },
    {
      integration_id: 'misp',
      integration_name: 'MISP',
      integration_type: 'threat_intel',
      base_url: process.env.MISP_URL || null,
      status: hasSecret('MISP_URL', 'MISP_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasSecret('MISP_URL', 'MISP_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasSecret('MISP_API_KEY'),
      warning: hasSecret('MISP_URL', 'MISP_API_KEY') ? null : 'MISP URL/API key not configured.',
      notes: 'Threat intelligence and IOC lifecycle integration.'
    },
    {
      integration_id: 'prometheus',
      integration_name: 'Prometheus',
      integration_type: 'metrics',
      base_url: process.env.PROMETHEUS_URL || null,
      status: hasSecret('PROMETHEUS_URL') ? 'configured' : 'not_configured',
      health_state: hasSecret('PROMETHEUS_URL') ? 'watch' : 'not_configured',
      secret_required: false,
      secret_configured: false,
      warning: hasSecret('PROMETHEUS_URL') ? null : 'Prometheus endpoint not configured.',
      notes: 'Optional infrastructure metrics integration.'
    },
    {
      integration_id: 'fortianalyzer',
      integration_name: 'FortiAnalyzer / Fortinet',
      integration_type: 'syslog_source',
      base_url: 'syslog://10.50.35.186:5514',
      status: 'configured',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Confirm FortiAnalyzer/FortiGate forwarding and parser mapping.',
      notes: 'Firewall logs should arrive through CyberSOC syslog receiver.'
    },
    {
      integration_id: 'waf',
      integration_name: 'WAF',
      integration_type: 'syslog_source',
      base_url: 'syslog://10.50.35.186:5514',
      status: 'configured',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Confirm WAF forwarding and parser mapping.',
      notes: 'WAF logs should arrive through CyberSOC syslog receiver.'
    },
    {
      integration_id: 'identity-ad',
      integration_name: 'Active Directory / Windows Events',
      integration_type: 'identity',
      base_url: 'wazuh://agents-or-winlogbeat',
      status: 'partial',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Requires Wazuh agents, Winlogbeat, or Windows event forwarding.',
      notes: 'Identity threat monitoring source.'
    }
  ];

  const client = await pool.connect();

  try {
    await client.query('begin');

    await client.query(`
      create table if not exists soc_integration_config (
        integration_id text primary key,
        integration_name text not null,
        integration_type text not null,
        base_url text,
        status text not null default 'not_configured',
        health_state text not null default 'unknown',
        secret_required boolean not null default false,
        secret_configured boolean not null default false,
        last_checked_at timestamptz,
        last_success_at timestamptz,
        warning text,
        notes text,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now()
      )
    `);

    for (const item of integrations) {
      await client.query(
        `
        insert into soc_integration_config (
          integration_id,
          integration_name,
          integration_type,
          base_url,
          status,
          health_state,
          secret_required,
          secret_configured,
          last_checked_at,
          warning,
          notes,
          updated_at
        )
        values ($1,$2,$3,$4,$5,$6,$7,$8,now(),$9,$10,now())
        on conflict (integration_id) do update set
          integration_name = excluded.integration_name,
          integration_type = excluded.integration_type,
          base_url = excluded.base_url,
          status = excluded.status,
          health_state = excluded.health_state,
          secret_required = excluded.secret_required,
          secret_configured = excluded.secret_configured,
          last_checked_at = now(),
          warning = excluded.warning,
          notes = excluded.notes,
          updated_at = now()
        `,
        [
          item.integration_id,
          item.integration_name,
          item.integration_type,
          item.base_url,
          item.status,
          item.health_state,
          item.secret_required,
          item.secret_configured,
          item.warning,
          item.notes
        ]
      );
    }

    await client.query(`
      create or replace view vw_soc_integration_config_status as
      select
        integration_id,
        integration_name,
        integration_type,
        base_url,
        status,
        health_state,
        secret_required,
        secret_configured,
        last_checked_at,
        last_success_at,
        warning,
        notes,
        updated_at
      from soc_integration_config
      order by
        case status
          when 'configured' then 1
          when 'partial' then 2
          when 'not_configured' then 3
          else 4
        end,
        integration_name
    `);

    const result = await client.query(`
      select
        integration_id,
        integration_name,
        integration_type,
        base_url,
        status,
        health_state,
        secret_required,
        secret_configured,
        last_checked_at,
        last_success_at,
        warning,
        notes,
        updated_at
      from vw_soc_integration_config_status
    `);

    await client.query('commit');

    return res.json({
      success: true,
      generatedAt,
      message: 'CyberSOC integration registry created/updated successfully.',
      freshness: {
        status: 'fresh',
        warnings: result.rows.filter((row) => row.warning).map((row) => `${row.integration_name}: ${row.warning}`)
      },
      sourceViews: ['soc_integration_config', 'vw_soc_integration_config_status'],
      data: {
        registered: result.rowCount,
        integrations: result.rows
      }
    });
  } catch (error) {
    try {
      await client.query('rollback');
    } catch (_) {}

    return res.status(500).json({
      success: false,
      generatedAt,
      error: 'Failed to register CyberSOC integrations.',
      detail: error instanceof Error ? error.message : String(error)
    });
  } finally {
    client.release();
    await pool.end().catch(() => {});
  }
});

router.get('/admin/integration-config', async (req, res) => {
  const { Pool } = require('pg');

  const pool = new Pool({
    host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
    port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
    user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
    password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
    database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
  });

  const generatedAt = new Date().toISOString();

  try {
    const result = await pool.query(`
      select
        integration_id,
        integration_name,
        integration_type,
        base_url,
        status,
        health_state,
        secret_required,
        secret_configured,
        last_checked_at,
        last_success_at,
        warning,
        notes,
        updated_at
      from vw_soc_integration_config_status
    `);

    return res.json({
      success: true,
      generatedAt,
      freshness: {
        status: result.rowCount > 0 ? 'fresh' : 'empty',
        warnings: []
      },
      sourceViews: ['vw_soc_integration_config_status'],
      data: {
        integrations: result.rows
      }
    });
  } catch (error) {
    return res.status(404).json({
      success: false,
      generatedAt,
      freshness: {
        status: 'missing',
        warnings: ['Integration registry has not been created yet. Run POST /api/soc/admin/register-integrations.']
      },
      sourceViews: ['vw_soc_integration_config_status'],
      data: {
        integrations: []
      },
      error: error instanceof Error ? error.message : String(error)
    });
  } finally {
    await pool.end().catch(() => {});
  }
});


// Wazuh Dashboard / Analyst Console launch metadata.
// Parent mount is /api/soc, final path: GET /api/soc/wazuh-console
router.get('/wazuh-console', async (req, res) => {
  const generatedAt = new Date().toISOString();
  const sourceViews = ['vw_soc_wazuh_console_status'];
  const warnings = [];

  try {
    let rows = [];

    try {
      const result = await db.raw(`
        select
          integration_id,
          integration_name,
          integration_type,
          base_url,
          status,
          health_state,
          secret_required,
          secret_configured,
          last_checked_at,
          last_success_at,
          warning,
          notes,
          updated_at
        from vw_soc_wazuh_console_status
        order by integration_name
      `);
      rows = result.rows || result || [];
    } catch (error) {
      warnings.push(`vw_soc_wazuh_console_status: ${error.message}`);
    }

    const dashboard = rows.find((row) => row.integration_id === 'wazuh-dashboard') || {};

    return res.json({
      success: true,
      generatedAt,
      freshness: {
        status: warnings.length ? 'partial' : (rows.length ? 'fresh' : 'missing'),
        warnings
      },
      sourceViews,
      sourceServices: ['wazuh-dashboard', 'wazuh-manager', 'wazuh-indexer'],
      data: {
        title: 'Wazuh Analyst Console',
        mode: 'external_console',
        recommendedRole: 'L1/L2 analyst',
        url: dashboard.base_url || process.env.WAZUH_DASHBOARD_URL || 'https://10.50.35.186:5601',
        internalUrl: process.env.WAZUH_DASHBOARD_INTERNAL || 'https://wazuh-dashboard:5601',
        integrations: rows,
        capabilities: [
          'Agent monitoring',
          'Wazuh alerts',
          'Vulnerability detection',
          'Security Configuration Assessment',
          'File Integrity Monitoring',
          'Rules and decoders',
          'Threat hunting',
          'Log analysis',
          'Active response visibility'
        ],
        cyberSocRole: [
          'Executive management portal',
          'Incident lifecycle',
          'SOAR approval queue',
          'CERT/GRC',
          'Reports and evidence',
          'Cross-platform command center'
        ],
        warnings
      }
    });
  } catch (error) {
    return res.status(500).json({
      success: false,
      generatedAt,
      freshness: {
        status: 'error',
        warnings: [error.message]
      },
      sourceViews,
      data: {
        url: process.env.WAZUH_DASHBOARD_URL || 'https://10.50.35.186:5601'
      }
    });
  }
});


module.exports = router;

router.post('/integrations/:id', async (req, res) => {
  const { status, config } = req.body;
  try {
    const [updated] = await db('integrations')
      .where({ id: req.params.id })
      .update({
        status: status,
        config: typeof config === 'string' ? config : JSON.stringify(config),
        updated_at: new Date()
      })
      .returning('*');

    res.json({ success: true, data: updated });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Integration update failed: ' + error.message });
  }
});

router.post('/integrations', async (req, res) => {
  const { id, name, vendor, type, status, config } = req.body;
  try {
    const [inserted] = await db('integrations').insert({
      id,
      name,
      vendor,
      type,
      status: status || 'configured',
      config: typeof config === 'string' ? config : JSON.stringify(config),
      created_at: new Date(),
      updated_at: new Date()
    }).returning('*');

    res.json({ success: true, data: inserted });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Integration creation failed: ' + error.message });
  }
});

const integrationHealthService = require('../services/IntegrationHealthService');

router.post('/admin/refresh-integration-health', async (req, res) => {
    try {
        const integrations = await db('integrations').select('*');
        for (const i of integrations) {
            const newStatus = await integrationHealthService.checkHealth(i);
            await db('integrations').where({ id: i.id }).update({ status: newStatus });
        }
        res.json({ success: true, message: 'Integration health refreshed' });
    } catch (e) {
        res.status(500).json({ success: false, message: e.message });
    }
});

router.post('/incidents/:id/containment', async (req, res) => {
  const { actionType, target } = req.body;
  try {
    const actionId = `act-${req.params.id}-${Date.now()}`;
    await db('containment_actions').insert({
      id: actionId,
      incident_id: req.params.id,
      action_type: actionType,
      status: 'pending',
      executed_by: req.user?.email || 'system'
    });
    res.json({ success: true, data: { actionId } });
  } catch (e) {
    res.status(500).json({ success: false, message: e.message });
  }
});

async function digitalTwin(req, res) {
  const sourceViews = ['vw_ui_asset_inventory', 'threat_events'];
  const warnings = [];
  const assets = await safeRaw('select * from vw_ui_asset_inventory limit 50', sourceViews, warnings, 'vw_ui_asset_inventory');
  
  res.json(buildEnvelope({
    twinMode: 'active',
    assets: assets.map(a => ({
        id: a.id,
        hostname: a.hostname,
        health: a.health,
        criticality: a.criticality,
        lastSeen: a.last_seen
    })),
    recommendations: []
  }, { sourceViews, warnings }));
}

router.get('/debug/incident-count', async (req, res) => {
    try {
        const count = await db('incidents').count('* as count').first();
        res.json({ count: count.count });
    } catch (e) {
        res.status(500).json({ error: e.message });
    }
});
