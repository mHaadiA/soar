const axios = require('axios');
const https = require('https');

function boolEnv(value, fallback = true) {
  if (value === undefined || value === null || value === '') return fallback;
  return !['0', 'false', 'no', 'off'].includes(String(value).toLowerCase());
}

function nowIso() {
  return new Date().toISOString();
}

function staleLabel(dateValue, staleHours = 24) {
  if (!dateValue) return 'unknown';
  const collected = new Date(dateValue).getTime();
  if (!Number.isFinite(collected)) return 'unknown';
  const ageHours = (Date.now() - collected) / 36e5;
  return ageHours <= staleHours ? 'current' : 'stale';
}

function severityRank(severity) {
  return { critical: 4, high: 3, medium: 2, low: 1, informational: 0 }[String(severity || '').toLowerCase()] ?? 0;
}

function countBy(items, selector) {
  return items.reduce((acc, item) => {
    const key = selector(item) || 'unknown';
    acc[key] = (acc[key] || 0) + 1;
    return acc;
  }, {});
}

class WazuhGrcService {
  constructor(env = process.env) {
    this.env = env;
    this.apiUrl = (env.WAZUH_API_URL || '').replace(/\/$/, '');
    this.apiUser = env.WAZUH_API_USER || '';
    this.apiPassword = env.WAZUH_API_PASSWORD || '';
    this.apiVerifyTls = boolEnv(env.WAZUH_API_VERIFY_TLS, true);
    this.indexerUrl = (env.WAZUH_INDEXER_URL || '').replace(/\/$/, '');
    this.indexerUser = env.WAZUH_INDEXER_USER || '';
    this.indexerPassword = env.WAZUH_INDEXER_PASSWORD || '';
    this.indexerVerifyTls = boolEnv(env.WAZUH_INDEXER_VERIFY_TLS, true);
    this.alertPattern = env.WAZUH_INDEX_PATTERN_ALERTS || 'wazuh-alerts-*';
    this.archivePattern = env.WAZUH_INDEX_PATTERN_ARCHIVES || 'wazuh-archives-*';
    this.timeout = Number(env.WAZUH_GRC_TIMEOUT_MS || 8000);
  }

  configured() {
    return Boolean(this.apiUrl || this.indexerUrl);
  }

  apiClient(headers = {}) {
    return axios.create({
      baseURL: this.apiUrl,
      timeout: this.timeout,
      headers,
      httpsAgent: new https.Agent({ rejectUnauthorized: this.apiVerifyTls })
    });
  }

  indexerClient() {
    return axios.create({
      baseURL: this.indexerUrl,
      timeout: this.timeout,
      auth: this.indexerUser ? { username: this.indexerUser, password: this.indexerPassword } : undefined,
      httpsAgent: new https.Agent({ rejectUnauthorized: this.indexerVerifyTls })
    });
  }

  async authenticate() {
    if (!this.apiUrl) {
      return { ok: false, warning: 'WAZUH_API_URL is not configured' };
    }
    if (!this.apiUser || !this.apiPassword) {
      return { ok: false, warning: 'Wazuh API credentials are not configured' };
    }

    try {
      const response = await this.apiClient().get('/security/user/authenticate', {
        auth: { username: this.apiUser, password: this.apiPassword }
      });
      const token = response.data?.data?.token || response.data?.token;
      if (!token) {
        return { ok: false, warning: 'Wazuh API authentication did not return a token' };
      }
      return { ok: true, token };
    } catch (error) {
      return { ok: false, warning: `Wazuh API authentication failed: ${error.message}` };
    }
  }

  async apiGet(path, token, params = {}) {
    const response = await this.apiClient({ Authorization: `Bearer ${token}` }).get(path, { params });
    return response.data?.data ?? response.data;
  }

  unwrapAffectedItems(payload) {
    if (Array.isArray(payload)) return payload;
    if (Array.isArray(payload?.affected_items)) return payload.affected_items;
    if (Array.isArray(payload?.data?.affected_items)) return payload.data.affected_items;
    if (Array.isArray(payload?.items)) return payload.items;
    return [];
  }

  async safeApi(path, token, params = {}) {
    try {
      const payload = await this.apiGet(path, token, params);
      return { ok: true, payload, items: this.unwrapAffectedItems(payload) };
    } catch (error) {
      return { ok: false, warning: `${path} unavailable: ${error.response?.status || error.message}` };
    }
  }

  async searchIndexer(pattern, body) {
    if (!this.indexerUrl) {
      return { ok: false, warning: 'WAZUH_INDEXER_URL is not configured' };
    }
    try {
      const response = await this.indexerClient().post(`/${encodeURIComponent(pattern)}/_search`, body);
      return { ok: true, payload: response.data };
    } catch (error) {
      return { ok: false, warning: `Wazuh indexer search failed for ${pattern}: ${error.response?.status || error.message}` };
    }
  }

  async diagnostics() {
    const collectedAt = nowIso();
    const checks = {
      configured: this.configured(),
      managerApi: { configured: Boolean(this.apiUrl), ok: false },
      auth: { ok: false },
      version: { ok: false },
      agents: { ok: false },
      sca: { ok: false },
      vulnerabilities: { ok: false },
      indexer: { configured: Boolean(this.indexerUrl), ok: false },
      alertIndex: { ok: false },
      archiveIndex: { ok: false }
    };
    const warnings = [];

    const auth = await this.authenticate();
    if (!auth.ok) {
      warnings.push(auth.warning);
    } else {
      checks.auth.ok = true;
      checks.managerApi.ok = true;
      const version = await this.safeApi('/manager/info', auth.token);
      checks.version = { ok: version.ok, value: version.payload?.version || version.items?.[0]?.version };
      if (!version.ok) warnings.push(version.warning);

      const agents = await this.safeApi('/agents', auth.token, { limit: 500 });
      checks.agents = { ok: agents.ok, count: agents.items.length };
      if (!agents.ok) warnings.push(agents.warning);

      const firstAgentId = agents.items.find((agent) => agent.id && agent.id !== '000')?.id || agents.items[0]?.id;
      if (firstAgentId) {
        const sca = await this.safeApi(`/sca/${firstAgentId}`, auth.token, { limit: 1 });
        checks.sca = { ok: sca.ok };
        if (!sca.ok) warnings.push(sca.warning);

        const vulnerabilities = await this.safeApi(`/vulnerability/${firstAgentId}`, auth.token, { limit: 1 });
        checks.vulnerabilities = { ok: vulnerabilities.ok };
        if (!vulnerabilities.ok) warnings.push(vulnerabilities.warning);
      } else if (agents.ok) {
        warnings.push('No Wazuh agents available for SCA or vulnerability checks');
      }
    }

    if (!this.indexerUrl) {
      warnings.push('WAZUH_INDEXER_URL is not configured');
    } else {
      try {
        const health = await this.indexerClient().get('/_cluster/health');
        checks.indexer = { configured: true, ok: true, status: health.data?.status };
      } catch (error) {
        checks.indexer = { configured: true, ok: false };
        warnings.push(`Wazuh indexer health check failed: ${error.response?.status || error.message}`);
      }

      const alertCheck = await this.searchIndexer(this.alertPattern, { size: 0, query: { match_all: {} } });
      checks.alertIndex = { ok: alertCheck.ok, pattern: this.alertPattern, count: alertCheck.payload?.hits?.total?.value };
      if (!alertCheck.ok) warnings.push(alertCheck.warning);

      const archiveCheck = await this.searchIndexer(this.archivePattern, { size: 0, query: { match_all: {} } });
      checks.archiveIndex = { ok: archiveCheck.ok, pattern: this.archivePattern, count: archiveCheck.payload?.hits?.total?.value };
      if (!archiveCheck.ok) warnings.push(archiveCheck.warning);
    }

    return {
      source: warnings.length ? 'degraded' : 'wazuh',
      last_collected_at: collectedAt,
      freshness: 'current',
      warnings,
      degraded: warnings.length > 0,
      checks
    };
  }

  normalizeAgent(agent) {
    return {
      id: agent.id,
      name: agent.name,
      status: agent.status || 'unknown',
      ip: agent.ip,
      group: Array.isArray(agent.group) ? agent.group.join(', ') : agent.group,
      node: agent.node_name || agent.node,
      os: [agent.os?.platform, agent.os?.name, agent.os?.version].filter(Boolean).join(' '),
      last_keep_alive: agent.lastKeepAlive || agent.last_keep_alive
    };
  }

  normalizeVulnerability(item, agent) {
    return {
      cve: item.cve || item.name,
      severity: String(item.severity || item.cvss3?.severity || item.cvss2?.severity || 'unknown').toLowerCase(),
      package: item.package?.name || item.package_name,
      version: item.package?.version || item.version,
      published: item.published || item.published_at,
      detected_at: item.detected_at || item.scan_time,
      agent_id: agent?.id || item.agent_id,
      agent_name: agent?.name || item.agent_name
    };
  }

  async collect() {
    const collectedAt = nowIso();
    const warnings = [];
    const data = {
      agents: [],
      sca: [],
      vulnerabilities: [],
      alerts: [],
      fimEvents: [],
      rootcheckEvents: [],
      activeResponseEvents: [],
      mitre: []
    };

    const auth = await this.authenticate();
    if (!auth.ok) {
      warnings.push(auth.warning);
    } else {
      const agentsResult = await this.safeApi('/agents', auth.token, { limit: 1000, sort: '+id' });
      if (agentsResult.ok) {
        data.agents = agentsResult.items.map((agent) => this.normalizeAgent(agent));
      } else {
        warnings.push(agentsResult.warning);
      }

      for (const agent of data.agents.slice(0, Number(this.env.WAZUH_GRC_AGENT_DETAIL_LIMIT || 50))) {
        const scaPolicies = await this.safeApi(`/sca/${agent.id}`, auth.token, { limit: 100 });
        if (scaPolicies.ok) {
          data.sca.push(...scaPolicies.items.map((policy) => ({ ...policy, agent_id: agent.id, agent_name: agent.name })));
        } else {
          warnings.push(scaPolicies.warning);
        }

        const vulnerabilities = await this.safeApi(`/vulnerability/${agent.id}`, auth.token, { limit: 500 });
        if (vulnerabilities.ok) {
          data.vulnerabilities.push(...vulnerabilities.items.map((item) => this.normalizeVulnerability(item, agent)));
        }
      }
    }

    const alertQuery = {
      size: 100,
      sort: [{ '@timestamp': { order: 'desc', unmapped_type: 'date' } }],
      query: { range: { '@timestamp': { gte: 'now-30d' } } }
    };
    const alerts = await this.searchIndexer(this.alertPattern, alertQuery);
    if (alerts.ok) {
      const hits = alerts.payload?.hits?.hits || [];
      data.alerts = hits.map((hit) => ({ id: hit._id, index: hit._index, ...(hit._source || {}) }));
      data.fimEvents = data.alerts.filter((event) => JSON.stringify(event.rule?.groups || event.groups || '').toLowerCase().includes('syscheck'));
      data.rootcheckEvents = data.alerts.filter((event) => JSON.stringify(event.rule?.groups || event.groups || '').toLowerCase().includes('rootcheck'));
      data.activeResponseEvents = data.alerts.filter((event) => JSON.stringify(event.rule?.groups || event.groups || '').toLowerCase().includes('active_response'));
      data.mitre = data.alerts.flatMap((event) => event.rule?.mitre?.id || []);
    } else {
      warnings.push(alerts.warning);
    }

    return {
      source: warnings.length ? 'degraded' : 'wazuh',
      last_collected_at: collectedAt,
      freshness: 'current',
      warnings: [...new Set(warnings)].filter(Boolean),
      degraded: warnings.length > 0,
      data,
      summaries: {
        agents_by_status: countBy(data.agents, (agent) => agent.status),
        vulnerability_severity: countBy(data.vulnerabilities, (vuln) => vuln.severity),
        alerts_by_level: countBy(data.alerts, (alert) => alert.rule?.level || alert.level),
        alerts_by_group: countBy(data.alerts.flatMap((alert) => alert.rule?.groups || alert.groups || []), (group) => group),
        sca_policy_count: data.sca.length,
        highest_vulnerability_severity: data.vulnerabilities.map((v) => v.severity).sort((a, b) => severityRank(b) - severityRank(a))[0]
      }
    };
  }

  toEvidence(collected) {
    const collectedAt = collected.last_collected_at || nowIso();
    const evidence = [];
    const add = (id, controlId, title, result, summary, details) => {
      evidence.push({
        id,
        framework_id: 'wazuh-derived',
        control_id: controlId,
        title,
        source_type: 'wazuh',
        source: 'wazuh',
        source_id: details?.source_id || null,
        result,
        summary,
        details,
        collected_at: collectedAt,
        freshness: staleLabel(collectedAt),
        confidence: 'high',
        evidence_lineage: {
          source: 'wazuh',
          adapter: 'WazuhGrcService',
          collected_at: collectedAt,
          raw_source_pointer: details?.raw_source_pointer || null
        }
      });
    };

    const agents = collected.data?.agents || [];
    if (agents.length) {
      add(
        'wazuh-agents-inventory',
        'WAZUH-ASSET-COVERAGE',
        'Wazuh agent inventory',
        agents.some((agent) => agent.status === 'active') ? 'pass' : 'partial',
        `${agents.length} Wazuh agents collected from the Manager API.`,
        { agents, counts: collected.summaries?.agents_by_status, raw_source_pointer: '/agents' }
      );
    }

    const sca = collected.data?.sca || [];
    if (sca.length) {
      const failed = sca.reduce((sum, policy) => sum + Number(policy.fail || policy.failed || policy.checks?.fail || 0), 0);
      add(
        'wazuh-sca-compliance',
        'WAZUH-SCA-COMPLIANCE',
        'Wazuh SCA policy evidence',
        failed > 0 ? 'fail' : 'pass',
        `${sca.length} SCA policies collected; ${failed} failed checks reported.`,
        { policies: sca, failed_checks: failed, raw_source_pointer: '/sca/{agent_id}' }
      );
    }

    const vulnerabilities = collected.data?.vulnerabilities || [];
    if (vulnerabilities.length) {
      const criticalHigh = vulnerabilities.filter((item) => ['critical', 'high'].includes(item.severity)).length;
      add(
        'wazuh-vulnerability-detector',
        'WAZUH-VULNERABILITY-MANAGEMENT',
        'Wazuh vulnerability detector evidence',
        criticalHigh > 0 ? 'fail' : 'partial',
        `${vulnerabilities.length} vulnerabilities collected; ${criticalHigh} critical/high.`,
        { vulnerabilities, severity: collected.summaries?.vulnerability_severity, raw_source_pointer: '/vulnerability/{agent_id}' }
      );
    }

    const alerts = collected.data?.alerts || [];
    if (alerts.length) {
      add(
        'wazuh-alert-monitoring',
        'WAZUH-LOGGING-MONITORING',
        'Wazuh alert history',
        'pass',
        `${alerts.length} alert events collected from ${collected.summaries?.alerts_by_group ? 'indexed Wazuh alerts' : 'the indexer'}.`,
        { alerts: alerts.slice(0, 50), by_level: collected.summaries?.alerts_by_level, by_group: collected.summaries?.alerts_by_group, raw_source_pointer: `${this.alertPattern}/_search` }
      );
    }

    if ((collected.data?.fimEvents || []).length || (collected.data?.rootcheckEvents || []).length) {
      add(
        'wazuh-integrity-configuration',
        'WAZUH-FIM-CONFIGURATION',
        'Wazuh integrity and configuration evidence',
        'partial',
        `${collected.data.fimEvents.length} FIM events and ${collected.data.rootcheckEvents.length} rootcheck events collected.`,
        { fim_events: collected.data.fimEvents.slice(0, 50), rootcheck_events: collected.data.rootcheckEvents.slice(0, 50), raw_source_pointer: `${this.alertPattern}/_search` }
      );
    }

    if ((collected.data?.activeResponseEvents || []).length) {
      add(
        'wazuh-active-response',
        'WAZUH-INCIDENT-RESPONSE',
        'Wazuh active response evidence',
        'pass',
        `${collected.data.activeResponseEvents.length} active response events collected.`,
        { active_response_events: collected.data.activeResponseEvents.slice(0, 50), raw_source_pointer: `${this.alertPattern}/_search` }
      );
    }

    return evidence;
  }
}

module.exports = WazuhGrcService;
