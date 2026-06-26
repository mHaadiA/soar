const crypto = require('crypto');

const VENDOR_ALIASES = {
  sangfor: ['sangfor', 'sangfor-edr', 'sangfor-ndr', 'sangfor-hci', 'sangfor-cloud'],
  fortinet: ['fortinet', 'fortigate', 'fortianalyzer', 'fortianalyser', 'fortiweb', 'fortiwaf', 'fortisandbox', 'fortideceptor', 'fortiztna', 'fortipam'],
  qradar: ['qradar', 'ibm qradar'],
  splunk: ['splunk'],
  cisco: ['cisco', 'asa', 'firepower', 'meraki', 'secure firewall', 'umbrella', 'ise', 'securex'],
  huawei: ['huawei', 'fabricinsight', 'fabric insight', 'sdn', 'cloudfabric'],
  microsoft: ['microsoft', 'defender', 'sentinel'],
  aws: ['aws', 'guardduty', 'cloudtrail'],
  azure: ['azure', 'entra'],
  gcp: ['gcp', 'google cloud']
};

function normalizeVendor(value = '') {
  const text = String(value || '').toLowerCase();
  for (const [vendor, aliases] of Object.entries(VENDOR_ALIASES)) {
    if (aliases.some((alias) => text.includes(alias))) {
      return vendor;
    }
  }
  return text || 'custom';
}

function normalizeSeverity(value, fallback = 'medium') {
  const text = String(value || '').toLowerCase();
  if (['emergency', 'alert', 'critical', 'crit', 'fatal', 'block', 'blocked'].some((item) => text.includes(item))) return 'critical';
  if (['high', 'attack', 'intrusion', 'malware', 'ransomware', 'exploit'].some((item) => text.includes(item))) return 'high';
  if (['medium', 'warning', 'warn', 'suspicious', 'policy'].some((item) => text.includes(item))) return 'medium';
  if (['low', 'info', 'notice', 'debug', 'informational'].some((item) => text.includes(item))) return 'low';
  return fallback;
}

function pick(...values) {
  return values.find((value) => value !== undefined && value !== null && String(value).trim() !== '');
}

function normalizeEvent(raw, context = {}) {
  const payload = raw && typeof raw === 'object' ? raw : { message: String(raw || '') };
  const vendor = normalizeVendor(pick(context.vendor, payload.vendor, payload.device_vendor, payload.product, payload.appName, payload.app_name, payload.source));
  const message = pick(payload.message, payload.msg, payload.description, payload.eventName, payload.event_name, payload.name, payload.raw_message, context.rawMessage, 'Security event');
  const source = pick(payload.source_ip, payload.src_ip, payload.srcip, payload.src, payload.source, payload.host, context.sourceAddress, 'unknown');
  const destination = pick(payload.destination_ip, payload.dest_ip, payload.dstip, payload.dst, payload.destination, payload.hostname, 'cybersoc');
  const timestamp = new Date(pick(payload.timestamp, payload.time, payload.date_time, payload.created_at, context.timestamp, Date.now()));
  const type = pick(payload.type, payload.event_type, payload.subtype, payload.category, `${vendor.toUpperCase()} Event`);

  return {
    id: `event-${Date.now()}-${crypto.randomBytes(4).toString('hex')}`,
    external_id: pick(payload.id, payload.event_id, payload.uuid, payload.logid, payload.eventid, null),
    timestamp: Number.isNaN(timestamp.getTime()) ? new Date() : timestamp,
    severity: normalizeSeverity(pick(payload.severity, payload.level, payload.priority, payload.risk, message), 'medium'),
    type: String(type),
    source: String(source),
    destination: String(destination),
    description: String(message),
    status: 'active',
    indicators: [
      payload.url,
      payload.domain,
      payload.hash,
      payload.file_hash,
      payload.sha256,
      payload.srcip,
      payload.dstip
    ].filter(Boolean),
    normalized: {
      vendor,
      product: pick(payload.product, payload.appName, payload.app_name, context.product, vendor),
      protocol: context.protocol || 'api',
      parser: context.parser || `${vendor}-generic`,
      raw: payload
    }
  };
}

module.exports = {
  normalizeEvent,
  normalizeSeverity,
  normalizeVendor
};
