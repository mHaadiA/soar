const axios = require('axios');
const https = require('https');
const xml2js = require('xml2js');
const logger = require('../utils/logger');
const db = require('../config/database');
const redis = require('../config/redis');
const { normalizeEvent } = require('./LogNormalizer');

const insecureHttpsAgent = new https.Agent({ rejectUnauthorized: false });

function isFalse(value) {
  return ['false', '0', 'no', 'off'].includes(String(value).toLowerCase());
}

function tlsOptionsForIntegration(integration, endpoint) {
  if (!String(endpoint || '').startsWith('https://')) return {};
  const config = integration.config || {};
  const explicitVerify = config.verify_ssl ?? config.verify_tls ?? config.rejectUnauthorized;
  if (explicitVerify !== undefined) {
    return isFalse(explicitVerify) ? { httpsAgent: insecureHttpsAgent } : {};
  }

  const wazuhUrl = process.env.WAZUH_API_URL || '';
  const endpointText = String(endpoint || '').toLowerCase();
  const isWazuhManager = endpointText.includes('wazuh-manager') || (wazuhUrl && endpointText.startsWith(wazuhUrl.toLowerCase()));
  const wazuhVerify = process.env.WAZUH_API_VERIFY_SSL ?? process.env.WAZUH_API_VERIFY_TLS ?? 'false';
  if (isWazuhManager && isFalse(wazuhVerify)) {
    return { httpsAgent: insecureHttpsAgent };
  }
  return {};
}

function parseJsonField(value, fallback = {}) {
  if (value == null || value === '') {
    return fallback;
  }

  if (typeof value === 'object') {
    return value;
  }

  if (typeof value === 'string') {
    try {
      return JSON.parse(value);
    } catch (error) {
      logger.warn('Failed to parse JSON field, using fallback', { error: error.message });
      return fallback;
    }
  }

  return fallback;
}

class IntegrationService {
  constructor(io) {
    this.io = io;
    this.integrations = new Map();
    this.pollIntervals = new Map();
  }

  async start() {
    logger.info('Starting Integration Service');
    await this.loadIntegrations();
    this.startPolling();
  }

  async loadIntegrations() {
    try {
      const integrations = await db('integrations').where('status', 'connected');
      
      for (const integration of integrations) {
        this.integrations.set(integration.id, {
          ...integration,
          config: parseJsonField(integration.config)
        });
      }
      
      logger.info(`Loaded ${integrations.length} active integrations`);
    } catch (error) {
      logger.error('Failed to load integrations:', error);
    }
  }

  startPolling() {
    for (const [id, integration] of this.integrations) {
      if (!this.isPollableType(integration.type)) {
        continue;
      }

      const interval = setInterval(() => {
        this.pollIntegration(integration);
      }, integration.poll_interval || 60000);
      
      this.pollIntervals.set(id, interval);
    }
  }

  async pollIntegration(integration) {
    try {
      if (integration.type === 'threat_intel') {
        await this.pollThreatIntel(integration);
        return;
      }

      if (integration.type === 'syslog') {
        return;
      }

      if (this.isPollableType(integration.type)) {
        await this.pollGenericApi(integration, integration.type);
        return;
      }

      switch (integration.type) {
        case 'threat_intel':
          await this.pollThreatIntel(integration);
          break;
        default:
          logger.warn(`Unknown integration type: ${integration.type}`);
      }
    } catch (error) {
      logger.error(`Failed to poll integration ${integration.name}:`, error);
      await this.updateIntegrationStatus(integration.id, 'error');
    }
  }

  async pollGenericApi(integration, defaultType = 'api') {
    const {
      endpoint,
      api_key,
      token,
      username,
      password,
      method = 'GET',
      auth_type = 'bearer',
      events_path = 'events',
      headers = {},
      params = {},
      payload = null
    } = integration.config;

    if (!endpoint) {
      throw new Error('Endpoint is required for API sync');
    }

    const requestHeaders = { ...headers };
    if (api_key || token) {
      if (auth_type === 'x-api-key') requestHeaders['X-API-Key'] = api_key || token;
      else if (auth_type === 'basic') requestHeaders.Authorization = `Basic ${Buffer.from(`${username || ''}:${password || api_key || token}`).toString('base64')}`;
      else requestHeaders.Authorization = `Bearer ${api_key || token}`;
    }

    const response = await axios.request({
      url: endpoint,
      method,
      headers: requestHeaders,
      params,
      data: payload,
      timeout: Number(integration.config.timeout_ms || 15000),
      ...tlsOptionsForIntegration(integration, endpoint)
    });

    const events = this.extractEvents(response.data, events_path);
    for (const event of events) {
      await this.processNormalizedEvent(event, integration, defaultType);
    }

    await this.updateLastPollTime(integration.id);
    await this.updateIntegrationMetrics(integration.id, events.length, 100);
    return events.length;
  }

  extractEvents(payload, path) {
    if (Array.isArray(payload)) return payload;
    if (!payload || typeof payload !== 'object') return [];
    const nested = String(path || '')
      .split('.')
      .filter(Boolean)
      .reduce((value, key) => (value && typeof value === 'object' ? value[key] : undefined), payload);
    const candidate = nested || payload.events || payload.alerts || payload.logs || payload.results || payload.data;
    return Array.isArray(candidate) ? candidate : [];
  }

  async processNormalizedEvent(rawEvent, integration, defaultType = 'api') {
    const normalized = normalizeEvent(rawEvent, {
      vendor: integration.vendor,
      protocol: integration.config.protocol || 'api',
      parser: integration.config.parser || `${integration.vendor}-${defaultType}`
    });

    const threatEvent = {
      id: normalized.id,
      external_id: normalized.external_id,
      integration_id: integration.id,
      asset_id: null,
      timestamp: normalized.timestamp,
      severity: normalized.severity,
      type: normalized.type,
      source: normalized.source,
      destination: normalized.destination,
      description: normalized.description,
      status: normalized.status,
      indicators: JSON.stringify(normalized.indicators || []),
      raw_data: JSON.stringify(normalized.normalized),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedEvent] = await db('threat_events').insert(threatEvent).returning('*');
    this.io?.emit('threat_event', insertedEvent);
    return insertedEvent;
  }

  async pollSIEM(integration) {
    const { endpoint, api_key, query } = integration.config;
    
    const response = await axios.get(`${endpoint}/api/events`, {
      headers: {
        'Authorization': `Bearer ${api_key}`,
        'Content-Type': 'application/json'
      },
      params: {
        query: query || 'severity:high OR severity:critical',
        limit: 100,
        since: await this.getLastPollTime(integration.id)
      }
    });

    const events = response.data.events || [];
    
    for (const event of events) {
      await this.processSecurityEvent(event, integration);
    }

    await this.updateLastPollTime(integration.id);
    await this.updateIntegrationMetrics(integration.id, events.length);
  }

  async pollEDR(integration) {
    const { endpoint, api_key } = integration.config;
    
    const response = await axios.get(`${endpoint}/api/v1/alerts`, {
      headers: {
        'X-API-Key': api_key,
        'Content-Type': 'application/json'
      },
      params: {
        status: 'new,in_progress',
        limit: 100,
        since: await this.getLastPollTime(integration.id)
      }
    });

    const alerts = response.data.alerts || [];
    
    for (const alert of alerts) {
      await this.processEDRAlert(alert, integration);
    }

    await this.updateLastPollTime(integration.id);
    await this.updateIntegrationMetrics(integration.id, alerts.length);
  }

  async pollFirewall(integration) {
    const { endpoint, username, password } = integration.config;
    
    // Example for Fortinet FortiGate API
    const authResponse = await axios.post(`${endpoint}/logincheck`, {
      username,
      secretkey: password
    });

    const cookies = authResponse.headers['set-cookie'];
    
    const response = await axios.get(`${endpoint}/api/v2/log/memory`, {
      headers: {
        'Cookie': cookies.join('; ')
      },
      params: {
        subtype: 'threat',
        count: 100
      }
    });

    const logs = response.data.results || [];
    
    for (const log of logs) {
      await this.processFirewallLog(log, integration);
    }

    await this.updateLastPollTime(integration.id);
    await this.updateIntegrationMetrics(integration.id, logs.length);
  }

  async pollThreatIntel(integration) {
    const { endpoint, api_key, feed_type } = integration.config;
    
    let response;
    
    switch (feed_type) {
      case 'stix':
        response = await axios.get(`${endpoint}/stix/indicators`, {
          headers: { 'Authorization': `Bearer ${api_key}` }
        });
        break;
      case 'misp':
        response = await axios.get(`${endpoint}/attributes/restSearch`, {
          headers: { 'Authorization': api_key },
          params: {
            returnFormat: 'json',
            published: 1,
            timestamp: await this.getLastPollTime(integration.id)
          }
        });
        break;
      default:
        response = await axios.get(endpoint, {
          headers: { 'Authorization': `Bearer ${api_key}` }
        });
    }

    const indicators = response.data.indicators || response.data.Attribute || [];
    
    for (const indicator of indicators) {
      await this.processThreatIndicator(indicator, integration);
    }

    await this.updateLastPollTime(integration.id);
    await this.updateIntegrationMetrics(integration.id, indicators.length);
  }

  async processSecurityEvent(event, integration) {
    const threatEvent = {
      external_id: event.id,
      integration_id: integration.id,
      timestamp: new Date(event.timestamp),
      severity: this.mapSeverity(event.severity),
      type: event.type || 'Security Event',
      source: event.source_ip || event.source,
      destination: event.dest_ip || event.destination,
      description: event.message || event.description,
      status: 'active',
      indicators: JSON.stringify(event.indicators || []),
      raw_data: JSON.stringify(event),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedEvent] = await db('threat_events').insert(threatEvent).returning('*');
    
    // Emit real-time event
    this.io.emit('threat_event', insertedEvent);
    
    // Trigger automated response if critical
    if (insertedEvent.severity === 'critical') {
      await this.triggerAutomatedResponse(insertedEvent);
    }

    logger.info(`Processed security event: ${insertedEvent.id}`);
  }

  async processEDRAlert(alert, integration) {
    const asset = await this.findOrCreateAsset(alert.hostname, alert.ip_address);
    
    const threatEvent = {
      external_id: alert.id,
      integration_id: integration.id,
      asset_id: asset.id,
      timestamp: new Date(alert.created_at),
      severity: this.mapSeverity(alert.severity),
      type: alert.type || 'EDR Alert',
      source: alert.source_ip,
      destination: alert.hostname,
      description: alert.description,
      status: 'active',
      indicators: JSON.stringify(alert.iocs || []),
      raw_data: JSON.stringify(alert),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedEvent] = await db('threat_events').insert(threatEvent).returning('*');
    
    this.io.emit('threat_event', insertedEvent);
    
    if (insertedEvent.severity === 'critical') {
      await this.triggerAutomatedResponse(insertedEvent);
    }
  }

  async processFirewallLog(log, integration) {
    const threatEvent = {
      external_id: log.eventid,
      integration_id: integration.id,
      timestamp: new Date(log.date + ' ' + log.time),
      severity: this.mapFirewallSeverity(log.level),
      type: 'Firewall Event',
      source: log.srcip,
      destination: log.dstip,
      description: log.msg,
      status: 'active',
      indicators: JSON.stringify([log.attack, log.service].filter(Boolean)),
      raw_data: JSON.stringify(log),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedEvent] = await db('threat_events').insert(threatEvent).returning('*');
    this.io.emit('threat_event', insertedEvent);
  }

  async processThreatIndicator(indicator, integration) {
    const ioc = {
      external_id: indicator.id || indicator.uuid,
      integration_id: integration.id,
      ioc: indicator.value || indicator.pattern,
      type: this.mapIndicatorType(indicator.type),
      confidence: indicator.confidence || 50,
      severity: this.mapSeverity(indicator.severity || 'medium'),
      source: integration.name,
      first_seen: new Date(indicator.first_seen || Date.now()),
      last_seen: new Date(indicator.last_seen || Date.now()),
      tags: JSON.stringify(indicator.tags || []),
      campaign: indicator.campaign || 'Unknown',
      attribution: indicator.attribution || 'Unknown',
      raw_data: JSON.stringify(indicator),
      created_at: new Date(),
      updated_at: new Date()
    };

    await db('threat_intelligence').insert(ioc).onConflict('ioc').merge();
    this.io.emit('threat_intel_update', ioc);
  }

  async findOrCreateAsset(hostname, ip) {
    let asset = await db('assets').where('name', hostname).orWhere('ip', ip).first();
    
    if (!asset) {
      [asset] = await db('assets').insert({
        name: hostname,
        ip: ip,
        type: 'workstation',
        status: 'online',
        risk_score: 50,
        last_seen: new Date(),
        created_at: new Date(),
        updated_at: new Date()
      }).returning('*');
    }
    
    return asset;
  }

  async triggerAutomatedResponse(event) {
    // Find applicable playbooks
    const playbooks = await db('playbooks')
      .where('trigger_type', 'event')
      .where('trigger_conditions', 'like', `%${event.severity}%`)
      .where('status', 'active');

    for (const playbook of playbooks) {
      await this.executePlaybook(playbook.id, event);
    }
  }

  async executePlaybook(playbookId, triggerEvent) {
    const execution = {
      playbook_id: playbookId,
      trigger_event_id: triggerEvent.id,
      status: 'running',
      progress: 0,
      started_at: new Date(),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedExecution] = await db('playbook_executions').insert(execution).returning('*');
    
    this.io.emit('playbook_started', insertedExecution);
    
    // Queue playbook execution
    const PlaybookService = require('./PlaybookService');
    const playbookService = new PlaybookService(this.io);
    await playbookService.executePlaybook(insertedExecution);
  }

  mapSeverity(severity) {
    const severityMap = {
      'critical': 'critical',
      'high': 'high',
      'medium': 'medium',
      'low': 'low',
      'info': 'low',
      'warning': 'medium',
      'error': 'high',
      'alert': 'critical'
    };
    
    return severityMap[severity?.toLowerCase()] || 'medium';
  }

  mapFirewallSeverity(level) {
    if (level === 'alert' || level === 'critical') return 'critical';
    if (level === 'warning' || level === 'high') return 'high';
    if (level === 'notice' || level === 'medium') return 'medium';
    return 'low';
  }

  mapIndicatorType(type) {
    const typeMap = {
      'ipv4-addr': 'ip',
      'domain-name': 'domain',
      'file': 'hash',
      'url': 'url',
      'email-addr': 'email'
    };
    
    return typeMap[type] || 'other';
  }

  async getLastPollTime(integrationId) {
    const result = await redis.get(`integration:${integrationId}:last_poll`);
    return result ? new Date(result) : new Date(Date.now() - 24 * 60 * 60 * 1000); // 24 hours ago
  }

  async updateLastPollTime(integrationId) {
    await redis.set(`integration:${integrationId}:last_poll`, new Date().toISOString());
  }

  async updateIntegrationStatus(integrationId, status) {
    await db('integrations').where('id', integrationId).update({
      status,
      updated_at: new Date()
    });
  }

  async updateIntegrationMetrics(integrationId, eventCount) {
    await db('integrations').where('id', integrationId).update({
      events_received: db.raw('events_received + ?', [eventCount]),
      status: 'connected',
      health_score: 100,
      last_sync: new Date(),
      updated_at: new Date()
    });
  }

  async addIntegration(integrationData) {
    const [integration] = await db('integrations').insert({
      ...integrationData,
      created_at: new Date(),
      updated_at: new Date()
    }).returning('*');

    this.integrations.set(integration.id, integration);
    
    if (integration.status === 'connected' && this.isPollableType(integration.type)) {
      const interval = setInterval(() => {
        this.pollIntegration(integration);
      }, integration.poll_interval || 60000);
      
      this.pollIntervals.set(integration.id, interval);
    }

    return integration;
  }

  async removeIntegration(integrationId) {
    const interval = this.pollIntervals.get(integrationId);
    if (interval) {
      clearInterval(interval);
      this.pollIntervals.delete(integrationId);
    }
    
    this.integrations.delete(integrationId);
    await db('integrations').where('id', integrationId).del();
  }

  async testIntegration(integrationData) {
    try {
      const testIntegration = {
        ...integrationData,
        config: parseJsonField(integrationData.config)
      };
      
      if (testIntegration.type === 'syslog') {
        return {
          success: true,
          message: `Syslog receiver ready on port ${testIntegration.config.port || process.env.SYSLOG_PORT || 5514}`
        };
      }

      if (testIntegration.type === 'threat_intel' || this.isPollableType(testIntegration.type)) {
        await this.testGenericConnection(testIntegration);
      } else {
        throw new Error(`Unsupported integration type: ${testIntegration.type}`);
      }
      
      return { success: true, message: 'Connection successful' };
    } catch (error) {
      return { success: false, message: error.message };
    }
  }

  isPollableType(type) {
    return [
      'siem',
      'edr',
      'ndr',
      'firewall',
      'waf',
      'cloud',
      'hci',
      'sandbox',
      'ztna',
      'pam',
      'deception',
      'sdn',
      'identity',
      'case_management',
      'xdr',
      'mail_security',
      'proxy'
    ].includes(type);
  }

  async testGenericConnection(integration) {
    const { endpoint, api_key, token, auth_type = 'bearer', health_path, headers = {} } = integration.config;
    if (!endpoint) {
      throw new Error('Endpoint is required');
    }

    const requestHeaders = { ...headers };
    if (api_key || token) {
      if (auth_type === 'x-api-key') requestHeaders['X-API-Key'] = api_key || token;
      else requestHeaders.Authorization = `Bearer ${api_key || token}`;
    }

    const defaultHealthPath = integration.type === 'siem'
      ? 'api/health'
      : integration.type === 'edr'
        ? 'api/v1/status'
        : '';
    const resolvedHealthPath = health_path || defaultHealthPath;
    const url = resolvedHealthPath ? `${String(endpoint).replace(/\/$/, '')}/${String(resolvedHealthPath).replace(/^\//, '')}` : endpoint;
    const response = await axios.get(url, { headers: requestHeaders, timeout: 10000, ...tlsOptionsForIntegration(integration, url) });
    if (response.status < 200 || response.status >= 400) {
      throw new Error(`Connection returned HTTP ${response.status}`);
    }
  }

  async testSIEMConnection(integration) {
    const { endpoint, api_key } = integration.config;
    
    const response = await axios.get(`${endpoint}/api/health`, {
      headers: { 'Authorization': `Bearer ${api_key}` },
      timeout: 10000
    });
    
    if (response.status !== 200) {
      throw new Error('SIEM connection failed');
    }
  }

  async testEDRConnection(integration) {
    const { endpoint, api_key } = integration.config;
    
    const response = await axios.get(`${endpoint}/api/v1/status`, {
      headers: { 'X-API-Key': api_key },
      timeout: 10000
    });
    
    if (response.status !== 200) {
      throw new Error('EDR connection failed');
    }
  }

  async testFirewallConnection(integration) {
    const { endpoint, username, password } = integration.config;
    
    const response = await axios.post(`${endpoint}/logincheck`, {
      username,
      secretkey: password
    }, { timeout: 10000 });
    
    if (!response.headers['set-cookie']) {
      throw new Error('Firewall authentication failed');
    }
  }

  stop() {
    for (const interval of this.pollIntervals.values()) {
      clearInterval(interval);
    }
    this.pollIntervals.clear();
    logger.info('Integration Service stopped');
  }
}

module.exports = IntegrationService;
