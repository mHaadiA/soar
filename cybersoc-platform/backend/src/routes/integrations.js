const express = require('express');
const { body, validationResult } = require('express-validator');
const IntegrationService = require('../services/IntegrationService');
const SyslogService = require('../services/SyslogService');
const db = require('../config/database');
const logger = require('../utils/logger');
const { normalizeEvent } = require('../services/LogNormalizer');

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
      throw new Error('Config must be valid JSON');
    }
  }

  return fallback;
}

function normalizeAllowedHosts(value) {
  if (Array.isArray(value)) {
    return value.map((item) => String(item).trim()).filter(Boolean);
  }

  if (typeof value === 'string') {
    return value
      .split(/[\n,]/)
      .map((item) => item.trim())
      .filter(Boolean);
  }

  if (value == null || value === '') {
    return [];
  }

  return [String(value).trim()].filter(Boolean);
}

function normalizeIntegrationConfig(rawConfig, rawAllowedHosts) {
  const config = { ...parseJsonField(rawConfig) };
  const allowedHostsSource = rawAllowedHosts !== undefined ? rawAllowedHosts : config.allowed_hosts;

  if (allowedHostsSource !== undefined) {
    config.allowed_hosts = normalizeAllowedHosts(allowedHostsSource);
  }

  return config;
}

const router = express.Router();
const supportedIntegrationTypes = [
  'edr',
  'ndr',
  'siem',
  'syslog',
  'firewall',
  'waf',
  'cloud',
  'hci',
  'threat_intel',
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
];
const supportedVendors = ['sangfor', 'fortinet', 'qradar', 'splunk', 'cisco', 'huawei', 'microsoft', 'aws', 'azure', 'gcp', 'custom'];
const integrationCatalog = [
  { vendor: 'sangfor', products: ['EDR', 'NDR', 'HCI', 'Cloud'], protocols: ['syslog', 'api', 'webhook'], types: ['edr', 'ndr', 'hci', 'cloud'] },
  { vendor: 'fortinet', products: ['FortiGate Firewall', 'FortiWeb WAF', 'FortiAnalyzer', 'FortiSandbox', 'FortiDeceptor', 'FortiZTNA', 'FortiPAM'], protocols: ['syslog', 'api', 'webhook'], types: ['firewall', 'waf', 'siem', 'sandbox', 'deception', 'ztna', 'pam'] },
  { vendor: 'qradar', products: ['IBM QRadar SIEM'], protocols: ['api', 'webhook', 'syslog'], types: ['siem'] },
  { vendor: 'splunk', products: ['Splunk Enterprise', 'Splunk HEC'], protocols: ['api', 'webhook', 'syslog'], types: ['siem'] },
  { vendor: 'cisco', products: ['ASA', 'Firepower', 'Secure Firewall', 'Meraki', 'ISE', 'Umbrella'], protocols: ['syslog', 'api', 'webhook'], types: ['firewall', 'ndr', 'identity', 'proxy'] },
  { vendor: 'huawei', products: ['SDN', 'FabricInsight', 'CloudFabric'], protocols: ['api', 'syslog', 'webhook'], types: ['sdn', 'ndr', 'cloud'] },
  { vendor: 'microsoft', products: ['Defender', 'Sentinel', 'Entra ID'], protocols: ['api', 'webhook'], types: ['edr', 'siem', 'cloud', 'identity', 'xdr'] },
  { vendor: 'aws', products: ['GuardDuty', 'CloudTrail', 'Security Hub'], protocols: ['api', 'webhook'], types: ['cloud'] },
  { vendor: 'azure', products: ['Microsoft Sentinel', 'Defender for Cloud'], protocols: ['api', 'webhook'], types: ['cloud', 'siem', 'xdr'] },
  { vendor: 'gcp', products: ['Security Command Center', 'Cloud Logging'], protocols: ['api', 'webhook'], types: ['cloud', 'siem'] },
  { vendor: 'custom', products: ['Generic API', 'Generic Syslog', 'Generic Webhook'], protocols: ['api', 'syslog', 'webhook'], types: supportedIntegrationTypes }
];
const syslogProbe = new SyslogService({ emit: () => {} });

router.get('/catalog', (req, res) => {
  res.json({
    success: true,
    vendors: supportedVendors,
    types: supportedIntegrationTypes,
    protocols: ['syslog_udp_tcp', 'rest_api', 'webhook', 'stix_misp', 'json_hec', 'cef_leef'],
    catalog: integrationCatalog
  });
});

// Get all integrations
router.get('/', async (req, res) => {
  try {
    const integrations = await db('integrations')
      .select('*')
      .orderBy('created_at', 'desc');

    res.json({
      success: true,
      data: integrations,
      integrations,
      source: 'database'
    });
  } catch (error) {
    logger.error('Failed to fetch integrations:', error);
    res.status(503).json({
      success: false,
      message: 'Integrations unavailable'
    });
  }
});

router.get('/status', async (req, res) => {
  try {
    const integrations = await db('integrations')
      .select('id', 'name', 'type', 'vendor', 'status', 'last_sync', 'events_received', 'health_score', 'updated_at')
      .orderBy('updated_at', 'desc');

    const connected = integrations.filter((item) => String(item.status).toLowerCase() === 'connected').length;
    const errorCount = integrations.filter((item) => ['error', 'failed'].includes(String(item.status).toLowerCase())).length;

    res.json({
      success: true,
      source: 'database',
      status: {
        total: integrations.length,
        connected,
        disconnected: integrations.length - connected - errorCount,
        error: errorCount
      },
      integrations,
      data: { integrations, total: integrations.length, connected, error: errorCount },
      last_updated: integrations[0]?.updated_at || null,
      warnings: []
    });
  } catch (error) {
    logger.error('Failed to fetch integration status:', error);
    res.status(503).json({ success: false, message: 'Integration status unavailable', integrations: [], warnings: [error.message] });
  }
});

// Get integration by ID
router.get('/:id', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    res.json({
      success: true,
      data: integration
    });
  } catch (error) {
    logger.error('Failed to fetch integration:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch integration'
    });
  }
});

// Create new integration
router.post('/', [
  body('name').notEmpty().withMessage('Name is required'),
  body('type').isIn(supportedIntegrationTypes)
    .withMessage('Invalid integration type'),
  body('vendor').notEmpty().withMessage('Vendor is required'),
  body('config').custom((value) => {
    if (typeof value === 'object' && value !== null) {
      return true;
    }

    if (typeof value === 'string') {
      JSON.parse(value);
      return true;
    }

    throw new Error('Config must be valid JSON');
  })
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const integrationData = {
      id: req.body.id || `integration-${Date.now()}`,
      name: req.body.name,
      type: req.body.type,
      vendor: req.body.vendor,
      config: normalizeIntegrationConfig(req.body.config, req.body.allowed_hosts),
      status: req.body.type === 'syslog' ? 'connected' : 'disconnected',
      poll_interval: Number(req.body.poll_interval || 60000),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [integration] = await db('integrations')
      .insert(integrationData)
      .returning('*');

    res.status(201).json({
      success: true,
      data: integration,
      message: 'Integration created successfully'
    });
  } catch (error) {
    logger.error('Failed to create integration:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to create integration'
    });
  }
});

// Update integration
router.put('/:id', [
  body('name').optional().notEmpty().withMessage('Name cannot be empty'),
  body('type').optional().isIn(supportedIntegrationTypes)
    .withMessage('Invalid integration type'),
  body('config').optional().custom((value) => {
    if (typeof value === 'object' && value !== null) {
      return true;
    }

    if (typeof value === 'string') {
      JSON.parse(value);
      return true;
    }

    throw new Error('Config must be valid JSON');
  })
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const updateData = {
      ...(req.body.name !== undefined && { name: req.body.name }),
      ...(req.body.type !== undefined && { type: req.body.type }),
      ...(req.body.vendor !== undefined && { vendor: req.body.vendor }),
      ...(req.body.config !== undefined || req.body.allowed_hosts !== undefined
        ? { config: normalizeIntegrationConfig(req.body.config, req.body.allowed_hosts) }
        : {}),
      ...(req.body.poll_interval !== undefined && { poll_interval: Number(req.body.poll_interval) || 60000 }),
      ...(req.body.status !== undefined && { status: req.body.status }),
      updated_at: new Date()
    };

    const [integration] = await db('integrations')
      .where('id', req.params.id)
      .update(updateData)
      .returning('*');

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    res.json({
      success: true,
      data: integration,
      message: 'Integration updated successfully'
    });
  } catch (error) {
    logger.error('Failed to update integration:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to update integration'
    });
  }
});

// Test integration connection
router.post('/:id/test', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    const integrationService = new IntegrationService();
    const result = await integrationService.testIntegration({
      ...integration,
      config: parseJsonField(integration.config)
    });

    res.json({
      success: result.success,
      message: result.message
    });
  } catch (error) {
    logger.error('Failed to test integration:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to test integration'
    });
  }
});

router.post('/:id/test-syslog', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    if (integration.type !== 'syslog') {
      return res.status(400).json({
        success: false,
        message: 'Synthetic syslog tests are only available for syslog integrations'
      });
    }

    const parsedConfig = parseJsonField(integration.config);
    const allowedHosts = normalizeAllowedHosts(parsedConfig.allowed_hosts);
    const sourceAddress = allowedHosts[0] || '127.0.0.1';
    const timestamp = new Date().toISOString();
    const rawMessage = `<134>1 ${timestamp} ${sourceAddress} Sangfor-EDR ${integration.id} TEST - Synthetic Sangfor syslog event from CyberSOC`;
    const insertedEvent = await syslogProbe.ingestMessage(rawMessage, sourceAddress, 'synthetic');

    res.json({
      success: true,
      message: `Synthetic syslog event sent for ${integration.name}`,
      event: insertedEvent
    });
  } catch (error) {
    logger.error('Failed to send synthetic syslog event:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to send synthetic syslog event'
    });
  }
});

router.post('/:id/webhook', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({ success: false, message: 'Integration not found' });
    }

    const config = parseJsonField(integration.config);
    const secret = config.webhook_secret;
    if (secret && req.get('x-cybersoc-secret') !== secret) {
      return res.status(401).json({ success: false, message: 'Invalid webhook secret' });
    }

    const payload = req.body && typeof req.body === 'object' ? req.body : { message: String(req.body || '') };
    const events = Array.isArray(payload) ? payload : (Array.isArray(payload.events) ? payload.events : [payload]);
    const inserted = [];

    for (const event of events) {
      const normalized = normalizeEvent(event, {
        vendor: integration.vendor,
        protocol: 'webhook',
        parser: config.parser || `${integration.vendor}-webhook`
      });

      const [threatEvent] = await db('threat_events').insert({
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
      }).returning('*');
      inserted.push(threatEvent);
    }

    await db('integrations').where('id', integration.id).update({
      status: 'connected',
      health_score: 100,
      events_received: db.raw('events_received + ?', [inserted.length]),
      last_sync: new Date(),
      updated_at: new Date()
    });

    res.json({ success: true, message: `Accepted ${inserted.length} webhook events`, events: inserted });
  } catch (error) {
    logger.error('Failed to ingest integration webhook:', error);
    res.status(500).json({ success: false, message: 'Webhook ingest failed' });
  }
});

// Enable/Disable integration
router.patch('/:id/status', [
  body('status').isIn(['connected', 'disconnected', 'error']).withMessage('Invalid status')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const [integration] = await db('integrations')
      .where('id', req.params.id)
      .update({
        status: req.body.status,
        updated_at: new Date()
      })
      .returning('*');

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    res.json({
      success: true,
      data: integration,
      message: `Integration ${req.body.status === 'connected' ? 'enabled' : 'disabled'} successfully`
    });
  } catch (error) {
    logger.error('Failed to update integration status:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to update integration status'
    });
  }
});

// Delete integration
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await db('integrations')
      .where('id', req.params.id)
      .del();

    if (!deleted) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    res.json({
      success: true,
      message: 'Integration deleted successfully'
    });
  } catch (error) {
    logger.error('Failed to delete integration:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to delete integration'
    });
  }
});

// Get integration metrics
router.get('/:id/metrics', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    const metrics = {
      events_24h: Number(integration.events_received || 0),
      errors_24h: integration.status === 'error' ? 1 : 0,
      uptime: integration.status === 'connected' ? 99.5 : 0,
      last_sync: integration.last_sync,
      health_score: integration.health_score
    };

    res.json({
      success: true,
      data: metrics
    });
  } catch (error) {
    logger.error('Failed to fetch integration metrics:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch integration metrics'
    });
  }
});

// Sync integration manually
router.post('/:id/sync', async (req, res) => {
  try {
    const integration = await db('integrations')
      .where('id', req.params.id)
      .first();

    if (!integration) {
      return res.status(404).json({
        success: false,
        message: 'Integration not found'
      });
    }

    if (integration.status !== 'connected') {
      return res.status(400).json({
        success: false,
        message: 'Integration is not connected'
      });
    }

    // Trigger manual sync
    const integrationService = new IntegrationService();
    await integrationService.pollIntegration({
      ...integration,
      config: parseJsonField(integration.config)
    });

    res.json({
      success: true,
      message: 'Manual sync triggered successfully'
    });
  } catch (error) {
    logger.error('Failed to trigger manual sync:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to trigger manual sync'
    });
  }
});

module.exports = router;
