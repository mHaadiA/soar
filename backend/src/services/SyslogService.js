const dgram = require('dgram');
const net = require('net');
const crypto = require('crypto');
const logger = require('../utils/logger');
const db = require('../config/database');
const { recordEventIngested } = require('../observability/metrics');
const { normalizeEvent, normalizeSeverity: normalizeVendorSeverity, normalizeVendor } = require('./LogNormalizer');

const SEVERITY_MAP = {
  0: 'emergency',
  1: 'alert',
  2: 'critical',
  3: 'high',
  4: 'medium',
  5: 'low',
  6: 'informational',
  7: 'debug'
};

function parseSyslogMessage(rawMessage) {
  const message = String(rawMessage || '').trim();
  const priMatch = message.match(/^<(\d+)>(.*)$/s);
  const pri = priMatch ? Number(priMatch[1]) : null;
  const payload = priMatch ? priMatch[2].trim() : message;
  const severity = pri != null ? SEVERITY_MAP[pri % 8] : 'informational';

  const rfc5424 = payload.match(/^(\d)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(?:-|(\S+))\s+(.*)$/s);
  if (rfc5424) {
    return {
      severity,
      timestamp: new Date(rfc5424[2]),
      host: rfc5424[3],
      appName: rfc5424[4],
      procId: rfc5424[5],
      msgId: rfc5424[6],
      message: rfc5424[8],
      raw: message
    };
  }

  const rfc3164 = payload.match(/^([A-Z][a-z]{2}\s+\d{1,2}\s+\d{2}:\d{2}:\d{2})\s+(\S+)\s+([^:]+):?\s*(.*)$/s);
  if (rfc3164) {
    const year = new Date().getFullYear();
    return {
      severity,
      timestamp: new Date(`${rfc3164[1]} ${year}`),
      host: rfc3164[2],
      appName: rfc3164[3],
      message: rfc3164[4] || rfc3164[3],
      raw: message
    };
  }

  return {
    severity,
    timestamp: new Date(),
    host: null,
    appName: null,
    message: payload,
    raw: message
  };
}

function normalizeSeverity(parsed) {
  const text = `${parsed.message || ''} ${parsed.raw || ''}`.toLowerCase();
  if (text.includes('critical') || text.includes('fatal')) return 'critical';
  if (text.includes('high') || text.includes('attack') || text.includes('intrusion')) return 'high';
  if (text.includes('warning') || text.includes('warn')) return 'medium';
  return parsed.severity || 'informational';
}

function parseKeyValueMessage(message) {
  const fields = {};
  String(message || '').replace(/([a-zA-Z0-9_.-]+)=("[^"]*"|'[^']*'|[^\s,]+)/g, (_, key, value) => {
    fields[key.toLowerCase()] = String(value).replace(/^['"]|['"]$/g, '');
    return _;
  });
  return fields;
}

class SyslogService {
  constructor(io) {
    this.io = io;
    this.udpServer = null;
    this.tcpServer = null;
    this.running = false;
    this.port = Number(process.env.SYSLOG_PORT || 5514);
  }

  start() {
    if (this.running) {
      return;
    }

    this.running = true;
    this.startUdpServer();
    this.startTcpServer();
    logger.info(`SyslogService started on port ${this.port} (UDP/TCP)`);
  }

  startUdpServer() {
    this.udpServer = dgram.createSocket('udp4');
    this.udpServer.on('message', (msg, rinfo) => {
      this.ingestMessage(msg.toString('utf8'), rinfo.address, 'udp').catch((error) => {
        logger.error('Failed to ingest UDP syslog message:', error);
      });
    });
    this.udpServer.on('error', (error) => logger.error('Syslog UDP server error:', error));
    this.udpServer.bind(this.port, '0.0.0.0');
  }

  startTcpServer() {
    this.tcpServer = net.createServer((socket) => {
      let buffer = '';
      socket.on('data', (chunk) => {
        buffer += chunk.toString('utf8');
        const lines = buffer.split(/\r?\n/);
        buffer = lines.pop() || '';
        lines.filter(Boolean).forEach((line) => {
          this.ingestMessage(line, socket.remoteAddress || 'tcp-client', 'tcp').catch((error) => {
            logger.error('Failed to ingest TCP syslog message:', error);
          });
        });
      });
    });

    this.tcpServer.on('error', (error) => logger.error('Syslog TCP server error:', error));
    this.tcpServer.listen(this.port, '0.0.0.0');
  }

  async resolveIntegration(parsed, sourceAddress) {
    const integrations = await db('integrations')
      .where({ type: 'syslog', status: 'connected' })
      .orderBy('updated_at', 'desc');

    if (!integrations.length) {
      return null;
    }

    const match = integrations.find((integration) => {
      let config = {};
      try {
        config = typeof integration.config === 'string'
          ? JSON.parse(integration.config || '{}')
          : (integration.config || {});
      } catch (error) {
        logger.warn(`Invalid syslog integration config for ${integration.id}; using defaults`);
        config = {};
      }
      const allowedHosts = Array.isArray(config.allowed_hosts) ? config.allowed_hosts : [];
      const matchHost = allowedHosts.length === 0 || allowedHosts.includes(sourceAddress) || allowedHosts.includes(parsed.host);
      const configuredVendor = normalizeVendor(config.vendor || integration.vendor);
      const parsedVendor = normalizeVendor(`${parsed.appName || ''} ${parsed.message || ''}`);
      const matchVendor = !configuredVendor || configuredVendor === 'custom' || parsedVendor === 'custom' || configuredVendor === parsedVendor;
      return matchHost && matchVendor;
    });

    return match || integrations[0];
  }

  async ingestMessage(rawMessage, sourceAddress, transport) {
    const parsed = parseSyslogMessage(rawMessage);
    const integration = await this.resolveIntegration(parsed, sourceAddress);
    const config = integration
      ? (typeof integration.config === 'string' ? JSON.parse(integration.config || '{}') : (integration.config || {}))
      : {};
    const kv = parseKeyValueMessage(parsed.message);
    const normalized = normalizeEvent({ ...kv, message: parsed.message, severity: normalizeSeverity(parsed), appName: parsed.appName, host: parsed.host }, {
      vendor: config.vendor || integration?.vendor,
      protocol: transport,
      parser: `${normalizeVendor(config.vendor || integration?.vendor || parsed.appName)}-syslog`,
      rawMessage,
      sourceAddress,
      timestamp: parsed.timestamp
    });
    const severity = normalizeVendorSeverity(normalized.severity, normalizeSeverity(parsed));
    const event = {
      id: `syslog-${Date.now()}-${crypto.randomBytes(4).toString('hex')}`,
      integration_id: integration ? integration.id : null,
      external_id: normalized.external_id,
      asset_id: null,
      timestamp: parsed.timestamp || new Date(),
      severity,
      type: normalized.type || (parsed.appName ? `${parsed.appName} Syslog` : 'Syslog Event'),
      source: normalized.source || parsed.host || sourceAddress || 'syslog',
      destination: normalized.destination || 'cybersoc',
      description: normalized.description || parsed.message || rawMessage,
      status: 'active',
      indicators: JSON.stringify(normalized.indicators || []),
      raw_data: JSON.stringify({
        raw_message: rawMessage,
        parsed,
        normalized: normalized.normalized,
        source_address: sourceAddress,
        transport
      }),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedEvent] = await db('threat_events').insert(event).returning('*');
    recordEventIngested('syslog');
    this.io?.emit('threat_event', insertedEvent);

    if (integration?.id) {
      await this.updateSyslogIntegrationMetrics(integration.id);
    }

    logger.info(`Ingested syslog event from ${sourceAddress} via ${transport}`);
    return insertedEvent;
  }

  async updateSyslogIntegrationMetrics(integrationId) {
    await db('integrations').where('id', integrationId).update({
      status: 'connected',
      events_received: db.raw('events_received + 1'),
      health_score: 100,
      last_sync: new Date(),
      updated_at: new Date()
    });
  }

  stop() {
    this.running = false;
    if (this.udpServer) {
      this.udpServer.close();
      this.udpServer = null;
    }
    if (this.tcpServer) {
      this.tcpServer.close();
      this.tcpServer = null;
    }
    logger.info('SyslogService stopped');
  }
}

module.exports = SyslogService;
