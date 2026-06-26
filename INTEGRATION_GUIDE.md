# CyberSOC Integration Guide

> **Implementation status — please read.** The checkmarks (✅) in "Supported Integrations"
> indicate *configurable targets*, not individually engineered, tested vendor connectors.
> Under the hood, all API-based integrations are handled by a **single generic poller**
> (`IntegrationService.pollGenericApi`) that issues a configurable HTTP request and extracts
> events from a JSON path — there is no per-vendor SDK, auth flow, or field-specific
> normalizer. The webhook receiver, STIX/TAXII, custom-connector, and CEF per-vendor
> normalization sections are reference examples/roadmap, not built-in features. Expect
> integration-specific work for any listed product; read this as "compatible in principle
> via generic REST polling," not "35 production-ready integrations." See `PROJECT_STATUS.md`.

## Overview

This guide provides comprehensive instructions for integrating CyberSOC with various security tools, SIEM platforms, and enterprise systems. The platform supports both API-based integrations and real-time data streaming.

## Supported Integrations

### 1. Endpoint Detection & Response (EDR)
- **Sangfor EDR Platform** ✅
- **CrowdStrike Falcon** ✅
- **Microsoft Defender for Endpoint** ✅
- **SentinelOne** ✅
- **Carbon Black** ✅

### 2. Network Detection & Response (NDR)
- **Sangfor NDR Engine** ✅
- **Darktrace** ✅
- **ExtraHop** ✅
- **Vectra AI** ✅

### 3. Firewalls & WAF
- **Fortinet FortiGate** ✅
- **Fortinet FortiWeb** ✅
- **Palo Alto Networks** ✅
- **Check Point** ✅
- **Cisco ASA** ✅

### 4. SIEM Platforms
- **Splunk** ✅
- **IBM QRadar** ✅
- **ArcSight** ✅
- **LogRhythm** ✅
- **Elastic Security** ✅

### 5. Cloud Security
- **AWS Security Hub** ✅
- **Azure Sentinel** ✅
- **Google Cloud Security Center** ✅
- **Sangfor Cloud Security** ✅

### 6. Threat Intelligence
- **MISP** ✅
- **AlienVault OTX** ✅
- **Recorded Future** ✅
- **ThreatConnect** ✅
- **VirusTotal** ✅

### 7. Infrastructure
- **Sangfor HCI** ✅
- **VMware vSphere** ✅
- **Microsoft Hyper-V** ✅
- **Nutanix** ✅

## Integration Methods

### 1. REST API Integration
Most modern security tools support REST API integration for real-time data exchange.

**Configuration Example:**
```json
{
  "name": "CrowdStrike Falcon",
  "type": "edr",
  "vendor": "crowdstrike",
  "config": {
    "endpoint": "https://api.crowdstrike.com",
    "client_id": "your_client_id",
    "client_secret": "your_client_secret",
    "poll_interval": 60000,
    "query_filter": "severity:['High','Critical']"
  }
}
```

### 2. Webhook Integration
For real-time event streaming from security tools to CyberSOC.

**Webhook Endpoint:**
```
POST https://your-cybersoc.com/api/webhooks/security-events
Authorization: Bearer <api_token>
Content-Type: application/json
```

### 3. Syslog Integration
Traditional syslog forwarding for legacy systems.

**Syslog Configuration:**
```
Destination: cybersoc.company.com:514
Protocol: TCP/UDP
Format: RFC3164 or RFC5424
Facility: Local0-Local7
```

### 4. STIX/TAXII Integration
For threat intelligence sharing using industry standards.

**TAXII Configuration:**
```json
{
  "taxii_server": "https://cybersoc.company.com/taxii2/",
  "collection_id": "threat-intelligence",
  "username": "taxii_user",
  "password": "secure_password",
  "poll_interval": 300000
}
```

## Detailed Integration Guides

### Sangfor EDR Platform

**Step 1: API Configuration**
1. Log into Sangfor EDR management console
2. Navigate to Settings > API Management
3. Create new API key with appropriate permissions
4. Note the API endpoint URL

**Step 2: CyberSOC Configuration**
```bash
curl -X POST https://cybersoc.company.com/api/integrations \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Sangfor EDR Platform",
    "type": "edr",
    "vendor": "sangfor",
    "config": {
      "endpoint": "https://edr.sangfor.com/api/v1",
      "api_key": "your_sangfor_api_key",
      "poll_interval": 60000,
      "alert_types": ["malware", "suspicious_activity", "policy_violation"]
    }
  }'
```

**Step 3: Test Connection**
```bash
curl -X POST https://cybersoc.company.com/api/integrations/1/test \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### Fortinet FortiGate Firewall

**Step 1: FortiGate Configuration**
1. Enable REST API access
2. Create API administrator user
3. Configure API key authentication

**FortiGate CLI Commands:**
```bash
config system api-user
    edit "cybersoc-api"
        set api-key "your_api_key"
        set accprofile "prof_admin"
        set vdom "root"
    next
end

config system interface
    edit "port1"
        set allowaccess https ssh ping
    next
end
```

**Step 2: CyberSOC Integration**
```json
{
  "name": "FortiGate Firewall",
  "type": "firewall",
  "vendor": "fortinet",
  "config": {
    "endpoint": "https://fortigate.company.com",
    "api_key": "your_fortigate_api_key",
    "poll_interval": 30000,
    "log_types": ["threat", "traffic", "event"],
    "severity_filter": ["high", "critical"]
  }
}
```

### Microsoft Defender for Endpoint

**Step 1: Azure AD App Registration**
1. Register application in Azure AD
2. Grant Microsoft Defender ATP permissions
3. Generate client secret

**Step 2: PowerShell Configuration**
```powershell
# Install Microsoft Graph PowerShell
Install-Module Microsoft.Graph -Force

# Connect to Microsoft Graph
Connect-MgGraph -Scopes "SecurityEvents.Read.All"

# Get application details
Get-MgApplication -Filter "displayName eq 'CyberSOC Integration'"
```

**Step 3: CyberSOC Setup**
```json
{
  "name": "Microsoft Defender ATP",
  "type": "edr",
  "vendor": "microsoft",
  "config": {
    "tenant_id": "your_tenant_id",
    "client_id": "your_client_id",
    "client_secret": "your_client_secret",
    "endpoint": "https://api.securitycenter.microsoft.com",
    "poll_interval": 120000
  }
}
```

### Splunk SIEM Integration

**Step 1: Splunk Configuration**
Create a new HTTP Event Collector (HEC) token:

```bash
# Splunk CLI
./splunk http-event-collector create cybersoc-token \
  -uri https://splunk.company.com:8089 \
  -auth admin:password
```

**Step 2: Search Head Configuration**
```splunk
# Create saved search for CyberSOC
| savedsearch "CyberSOC Threat Events" 
| search index=security severity=high OR severity=critical 
| eval cybersoc_event=json_object("timestamp", _time, "severity", severity, "source", src_ip, "destination", dest_ip, "description", message)
| collect index=cybersoc_export
```

**Step 3: CyberSOC Integration**
```json
{
  "name": "Splunk SIEM",
  "type": "siem",
  "vendor": "splunk",
  "config": {
    "endpoint": "https://splunk.company.com:8089",
    "username": "cybersoc_user",
    "password": "secure_password",
    "search_query": "index=security severity=high OR severity=critical",
    "poll_interval": 300000
  }
}
```

### AWS Security Hub Integration

**Step 1: IAM Role Creation**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "securityhub:GetFindings",
        "securityhub:BatchImportFindings",
        "securityhub:BatchUpdateFindings"
      ],
      "Resource": "*"
    }
  ]
}
```

**Step 2: AWS CLI Configuration**
```bash
aws iam create-role --role-name CyberSOC-SecurityHub \
  --assume-role-policy-document file://trust-policy.json

aws iam attach-role-policy --role-name CyberSOC-SecurityHub \
  --policy-arn arn:aws:iam::aws:policy/AWSSecurityHubReadOnlyAccess
```

**Step 3: CyberSOC Configuration**
```json
{
  "name": "AWS Security Hub",
  "type": "cloud",
  "vendor": "aws",
  "config": {
    "region": "us-east-1",
    "access_key_id": "your_access_key",
    "secret_access_key": "your_secret_key",
    "role_arn": "arn:aws:iam::123456789012:role/CyberSOC-SecurityHub",
    "poll_interval": 180000
  }
}
```

### MISP Threat Intelligence

**Step 1: MISP API Key**
1. Log into MISP instance
2. Navigate to Global Actions > My Profile
3. Generate new API key

**Step 2: CyberSOC Configuration**
```json
{
  "name": "MISP Threat Intelligence",
  "type": "threat_intel",
  "vendor": "misp",
  "config": {
    "endpoint": "https://misp.company.com",
    "api_key": "your_misp_api_key",
    "feed_type": "misp",
    "poll_interval": 600000,
    "published_only": true,
    "tags": ["apt", "malware", "c2"]
  }
}
```

## Custom Integration Development

### Creating Custom Connectors

**Step 1: Connector Template**
```javascript
class CustomConnector {
  constructor(config) {
    this.config = config;
    this.client = new CustomAPIClient(config);
  }

  async poll() {
    try {
      const events = await this.client.getSecurityEvents({
        since: this.getLastPollTime(),
        severity: ['high', 'critical']
      });

      for (const event of events) {
        await this.processEvent(event);
      }

      this.updateLastPollTime();
    } catch (error) {
      console.error('Polling failed:', error);
    }
  }

  async processEvent(event) {
    const normalizedEvent = {
      timestamp: new Date(event.timestamp),
      severity: this.mapSeverity(event.severity),
      type: event.type,
      source: event.source_ip,
      destination: event.dest_ip,
      description: event.message,
      indicators: event.iocs || [],
      raw_data: event
    };

    await this.sendToCyberSOC(normalizedEvent);
  }

  mapSeverity(severity) {
    const severityMap = {
      'critical': 'critical',
      'high': 'high',
      'medium': 'medium',
      'low': 'low'
    };
    return severityMap[severity.toLowerCase()] || 'medium';
  }

  async sendToCyberSOC(event) {
    const response = await fetch('https://cybersoc.company.com/api/threats', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${this.config.cybersoc_token}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(event)
    });

    if (!response.ok) {
      throw new Error(`Failed to send event: ${response.statusText}`);
    }
  }
}
```

### Webhook Integration

**Step 1: Webhook Receiver**
```javascript
app.post('/api/webhooks/security-events', authenticateWebhook, (req, res) => {
  const event = req.body;
  
  // Validate webhook signature
  if (!validateWebhookSignature(req)) {
    return res.status(401).json({ error: 'Invalid signature' });
  }

  // Process the event
  processSecurityEvent(event);
  
  res.status(200).json({ status: 'received' });
});

function validateWebhookSignature(req) {
  const signature = req.headers['x-webhook-signature'];
  const payload = JSON.stringify(req.body);
  const expectedSignature = crypto
    .createHmac('sha256', process.env.WEBHOOK_SECRET)
    .update(payload)
    .digest('hex');
  
  return signature === `sha256=${expectedSignature}`;
}
```

**Step 2: Configure Source System**
Configure your security tool to send webhooks to:
```
POST https://cybersoc.company.com/api/webhooks/security-events
X-Webhook-Signature: sha256=<signature>
Content-Type: application/json
```

## Data Normalization

### Common Event Format (CEF)
CyberSOC normalizes all incoming events to a common format:

```json
{
  "timestamp": "2024-01-15T14:23:45Z",
  "severity": "critical|high|medium|low",
  "type": "Event Type",
  "source": "Source IP/System",
  "destination": "Destination IP/System",
  "description": "Human readable description",
  "status": "active|investigating|resolved",
  "indicators": ["IOC1", "IOC2"],
  "metadata": {
    "integration_id": 123,
    "external_id": "ext_123",
    "raw_data": {...}
  }
}
```

### Field Mapping Examples

**Fortinet FortiGate:**
```javascript
const fortinetMapping = {
  'date': 'timestamp',
  'level': 'severity',
  'subtype': 'type',
  'srcip': 'source',
  'dstip': 'destination',
  'msg': 'description'
};
```

**CrowdStrike Falcon:**
```javascript
const crowdstrikeMapping = {
  'timestamp': 'timestamp',
  'severity': 'severity',
  'detection_name': 'type',
  'local_ip': 'source',
  'remote_ip': 'destination',
  'description': 'description'
};
```

## Troubleshooting

### Common Issues

**1. Authentication Failures**
```bash
# Test API connectivity
curl -X GET https://api.vendor.com/health \
  -H "Authorization: Bearer YOUR_TOKEN"

# Check token expiration
jwt-cli decode YOUR_JWT_TOKEN
```

**2. SSL/TLS Issues**
```bash
# Test SSL connection
openssl s_client -connect api.vendor.com:443 -servername api.vendor.com

# Check certificate validity
curl -vI https://api.vendor.com
```

**3. Rate Limiting**
```javascript
// Implement exponential backoff
async function pollWithBackoff(integration, attempt = 1) {
  try {
    await integration.poll();
  } catch (error) {
    if (error.status === 429 && attempt < 5) {
      const delay = Math.pow(2, attempt) * 1000;
      setTimeout(() => pollWithBackoff(integration, attempt + 1), delay);
    } else {
      throw error;
    }
  }
}
```

### Debugging Tools

**1. Integration Health Check**
```bash
curl -X GET https://cybersoc.company.com/api/integrations/1/health \
  -H "Authorization: Bearer YOUR_TOKEN"
```

**2. Event Flow Monitoring**
```bash
# Monitor real-time events
wscat -c wss://cybersoc.company.com/socket.io/?token=YOUR_TOKEN
```

**3. Log Analysis**
```bash
# Check integration logs
docker logs cybersoc-backend | grep "integration:1"

# Monitor error rates
grep "ERROR" /var/log/cybersoc/integration.log | tail -100
```

## Performance Optimization

### Batch Processing
```javascript
// Process events in batches
async function processBatch(events) {
  const batchSize = 100;
  for (let i = 0; i < events.length; i += batchSize) {
    const batch = events.slice(i, i + batchSize);
    await Promise.all(batch.map(processEvent));
  }
}
```

### Caching Strategy
```javascript
// Cache frequently accessed data
const cache = new Map();

async function getCachedData(key, fetchFunction, ttl = 300000) {
  if (cache.has(key)) {
    const { data, timestamp } = cache.get(key);
    if (Date.now() - timestamp < ttl) {
      return data;
    }
  }
  
  const data = await fetchFunction();
  cache.set(key, { data, timestamp: Date.now() });
  return data;
}
```

### Connection Pooling
```javascript
// HTTP connection pooling
const https = require('https');
const agent = new https.Agent({
  keepAlive: true,
  maxSockets: 10,
  maxFreeSockets: 5,
  timeout: 60000
});

const client = axios.create({
  httpsAgent: agent,
  timeout: 30000
});
```

## Security Best Practices

### 1. API Key Management
- Store API keys in secure key management systems
- Rotate keys regularly (every 90 days)
- Use least privilege access principles
- Monitor API key usage

### 2. Network Security
- Use VPN or private networks for integration traffic
- Implement IP whitelisting where possible
- Enable TLS 1.2+ for all communications
- Use certificate pinning for critical integrations

### 3. Data Protection
- Encrypt sensitive data in transit and at rest
- Implement data retention policies
- Sanitize logs to remove sensitive information
- Use secure protocols (HTTPS, SFTP, etc.)

### 4. Monitoring & Alerting
- Monitor integration health and performance
- Set up alerts for integration failures
- Track data flow and processing rates
- Implement anomaly detection for integration behavior

## Support & Resources

### Documentation
- [API Reference](./API_DOCUMENTATION.md)
- [Deployment Guide](./DEPLOYMENT.md)
- [Security Guide](./SECURITY.md)

### Community
- GitHub Issues: https://github.com/company/cybersoc/issues
- Community Forum: https://community.cybersoc.com
- Slack Channel: #cybersoc-integrations

### Professional Support
- Email: support@cybersoc.company.com
- Phone: +1-800-CYBERSOC
- Enterprise Support Portal: https://support.cybersoc.com

### Training & Certification
- Integration Workshop: Monthly online sessions
- Certification Program: CyberSOC Integration Specialist
- Custom Training: Available for enterprise customers