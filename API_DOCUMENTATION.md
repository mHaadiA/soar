# CyberSOC Enterprise SIEM/SOAR API Documentation

> **Implementation status — please read.** This document describes the intended API
> surface. Auth, threats, alerts, incidents, assets, honeypots, forensics, intelligence,
> compliance, and integration **CRUD routes exist and work**, but some behaviors are not
> yet implemented:
> - **SOAR playbook execution is a stub.** `POST /api/playbooks/:id/execute` records an
>   execution and emits `playbook_started`, but no playbook steps run and
>   `playbook_completed` is never emitted (the execution is marked `skipped`).
> - **Integrations** are serviced by a single generic HTTP poller, so per-vendor fields,
>   `events_received`, and `health_score` are illustrative, not vendor-validated.
> - Example payloads/metrics (e.g. `events_per_second`, sample IOCs/timestamps) are
>   representative sample data, not live output.
>
> Treat unticked features as roadmap items. See `PROJECT_STATUS.md`.

## Overview

The CyberSOC Backend API provides comprehensive endpoints for security operations, threat management, and system integration. This RESTful API supports real-time communication via WebSockets and includes robust authentication and authorization mechanisms.

## Base URL
```
Production: https://api.cybersoc.company.com
Development: http://localhost:3001
```

## Authentication

### JWT Token Authentication
All API endpoints (except `/auth/login` and `/health`) require JWT authentication.

**Header Format:**
```
Authorization: Bearer <jwt_token>
```

### Login
```http
POST /api/auth/login
Content-Type: application/json

{
  "username": "analyst@company.com",
  "password": "secure_password"
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "user": {
      "id": 1,
      "username": "analyst",
      "email": "analyst@company.com",
      "role": "analyst"
    }
  }
}
```

## Core API Endpoints

### 1. Threat Events

#### Get All Threat Events
```http
GET /api/threats
```

**Query Parameters:**
- `page` (integer): Page number (default: 1)
- `limit` (integer): Items per page (default: 50)
- `severity` (string): Filter by severity (critical, high, medium, low)
- `status` (string): Filter by status (active, investigating, resolved)
- `from` (datetime): Start date filter
- `to` (datetime): End date filter

**Response:**
```json
{
  "success": true,
  "data": {
    "events": [
      {
        "id": 1,
        "timestamp": "2024-01-15T14:23:45Z",
        "severity": "critical",
        "type": "Advanced Persistent Threat",
        "source": "192.168.1.45",
        "destination": "10.0.0.12",
        "description": "APT29 lateral movement detected",
        "status": "investigating",
        "indicators": ["Cobalt Strike", "Living off the Land"],
        "created_at": "2024-01-15T14:23:45Z"
      }
    ],
    "pagination": {
      "page": 1,
      "limit": 50,
      "total": 247,
      "pages": 5
    }
  }
}
```

#### Create Threat Event
```http
POST /api/threats
Content-Type: application/json

{
  "timestamp": "2024-01-15T14:23:45Z",
  "severity": "high",
  "type": "Malware Detection",
  "source": "192.168.1.100",
  "destination": "10.0.0.5",
  "description": "Suspicious executable detected",
  "indicators": ["PE File", "Network Communication"]
}
```

#### Update Threat Event
```http
PUT /api/threats/:id
Content-Type: application/json

{
  "status": "resolved",
  "assigned_to": 2
}
```

### 2. Asset Management

#### Get All Assets
```http
GET /api/assets
```

**Query Parameters:**
- `type` (string): Filter by asset type
- `status` (string): Filter by status
- `criticality` (string): Filter by criticality level

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "name": "DC-Primary-01",
      "type": "server",
      "ip": "10.0.0.1",
      "status": "online",
      "risk_score": 85,
      "criticality": "critical",
      "vulnerabilities": 3,
      "last_seen": "2024-01-15T14:23:45Z"
    }
  ]
}
```

#### Create Asset
```http
POST /api/assets
Content-Type: application/json

{
  "name": "Web-Server-01",
  "type": "server",
  "ip": "10.0.1.100",
  "os": "Ubuntu 22.04 LTS",
  "location": "Data Center A",
  "owner": "IT Operations",
  "criticality": "high"
}
```

### 3. Honeypots

#### Get All Honeypots
```http
GET /api/honeypots
```

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "name": "SSH-Honeypot-DMZ",
      "type": "ssh",
      "status": "triggered",
      "interactions": 147,
      "last_activity": "2024-01-15T14:20:00Z",
      "attackers": ["203.0.113.15", "185.220.101.42"],
      "techniques": ["Brute Force", "Dictionary Attack"]
    }
  ]
}
```

#### Deploy Honeypot
```http
POST /api/honeypots
Content-Type: application/json

{
  "name": "Web-Honeypot-Internal",
  "type": "web",
  "location_x": 2.5,
  "location_y": -1.0,
  "location_z": 0.0,
  "config": {
    "port": 8080,
    "service": "apache",
    "fake_content": true
  }
}
```

### 4. Digital Forensics

#### Get Forensic Cases
```http
GET /api/forensics/cases
```

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "title": "APT29 - Cozy Bear Investigation",
      "investigator_id": 3,
      "status": "investigating",
      "priority": "critical",
      "artifacts": 347,
      "created_at": "2024-01-14T10:00:00Z"
    }
  ]
}
```

#### Create Forensic Case
```http
POST /api/forensics/cases
Content-Type: application/json

{
  "title": "Ransomware Incident Investigation",
  "priority": "critical",
  "description": "Investigation of ransomware attack on finance department"
}
```

#### Add Evidence
```http
POST /api/forensics/cases/:id/evidence
Content-Type: multipart/form-data

{
  "name": "Memory Dump - Finance-PC-01",
  "type": "memory",
  "file": <binary_data>,
  "collected_at": "2024-01-15T14:00:00Z"
}
```

### 5. Threat Intelligence

#### Get IOCs
```http
GET /api/intelligence/iocs
```

**Query Parameters:**
- `type` (string): IOC type (ip, domain, hash, url, email)
- `confidence` (integer): Minimum confidence score
- `source` (string): Intelligence source

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "ioc": "185.220.101.182",
      "type": "ip",
      "confidence": 95,
      "severity": "critical",
      "source": "CrowdStrike Falcon X",
      "campaign": "SolarWinds Supply Chain",
      "attribution": "Russian Federation - SVR",
      "first_seen": "2024-01-10T00:00:00Z",
      "last_seen": "2024-01-15T13:00:00Z"
    }
  ]
}
```

#### Add IOC
```http
POST /api/intelligence/iocs
Content-Type: application/json

{
  "ioc": "evil-domain.com",
  "type": "domain",
  "confidence": 85,
  "severity": "high",
  "source": "Internal Analysis",
  "tags": ["malware", "c2"],
  "campaign": "Custom Campaign"
}
```

### 6. SOAR Playbooks

#### Get Playbooks
```http
GET /api/playbooks
```

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "name": "APT Response - Full Containment",
      "description": "Automated response for APT detection",
      "trigger_type": "event",
      "status": "active",
      "steps": [
        {
          "id": 1,
          "name": "Isolate Affected Systems",
          "action": "isolate_asset",
          "parameters": {"asset_id": "{{event.asset_id}}"}
        }
      ]
    }
  ]
}
```

#### Execute Playbook
```http
POST /api/playbooks/:id/execute
Content-Type: application/json

{
  "trigger_event_id": 123,
  "parameters": {
    "asset_id": 456
  }
}
```

#### Get Playbook Executions
```http
GET /api/playbooks/executions
```

### 7. Integrations

#### Get All Integrations
```http
GET /api/integrations
```

**Response:**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "name": "Sangfor EDR Platform",
      "type": "edr",
      "vendor": "sangfor",
      "status": "connected",
      "last_sync": "2024-01-15T14:22:00Z",
      "events_received": 15420,
      "health_score": 98
    }
  ]
}
```

#### Create Integration
```http
POST /api/integrations
Content-Type: application/json

{
  "name": "FortiGate Firewall",
  "type": "firewall",
  "vendor": "fortinet",
  "config": {
    "endpoint": "https://firewall.company.com",
    "username": "api_user",
    "password": "secure_password",
    "poll_interval": 30000
  }
}
```

#### Test Integration
```http
POST /api/integrations/:id/test
```

### 8. Dashboard & Analytics

#### Get Dashboard Metrics
```http
GET /api/dashboard/metrics
```

**Response:**
```json
{
  "success": true,
  "data": {
    "active_threats": 23,
    "assets_protected": 1247,
    "honeypot_hits": 89,
    "soar_playbooks": 15,
    "zero_trust_score": 87,
    "events_per_second": 847
  }
}
```

#### Get Threat Timeline
```http
GET /api/dashboard/timeline
```

#### Get Asset Health
```http
GET /api/dashboard/assets/health
```

## WebSocket Events

### Connection
```javascript
const socket = io('http://localhost:3001', {
  auth: {
    token: 'your_jwt_token'
  }
});
```

### Real-time Events
- `threat_event` - New threat event detected
- `correlated_alert` - Correlated threat alert
- `playbook_started` - SOAR playbook execution started
- `playbook_completed` - SOAR playbook execution completed
- `asset_status_change` - Asset status updated
- `honeypot_triggered` - Honeypot interaction detected
- `threat_intel_update` - New threat intelligence received

### Subscribe to Events
```javascript
socket.emit('subscribe', 'threat_events');
socket.emit('subscribe', 'playbook_executions');

socket.on('threat_event', (event) => {
  console.log('New threat event:', event);
});
```

## Error Handling

### Standard Error Response
```json
{
  "success": false,
  "message": "Error description",
  "errors": [
    {
      "field": "email",
      "message": "Invalid email format"
    }
  ]
}
```

### HTTP Status Codes
- `200` - Success
- `201` - Created
- `400` - Bad Request
- `401` - Unauthorized
- `403` - Forbidden
- `404` - Not Found
- `422` - Validation Error
- `500` - Internal Server Error

## Rate Limiting

- **General API**: 1000 requests per 15 minutes per IP
- **Authentication**: 5 login attempts per 15 minutes per IP
- **File Upload**: 10 uploads per hour per user

## Integration Examples

### Sangfor EDR Integration
```json
{
  "name": "Sangfor EDR Platform",
  "type": "edr",
  "vendor": "sangfor",
  "config": {
    "endpoint": "https://edr.sangfor.com/api",
    "api_key": "your_api_key",
    "poll_interval": 60000,
    "query_filter": "severity:high OR severity:critical"
  }
}
```

### Fortinet Firewall Integration
```json
{
  "name": "FortiGate Firewall",
  "type": "firewall",
  "vendor": "fortinet",
  "config": {
    "endpoint": "https://fortigate.company.com",
    "username": "api_user",
    "password": "secure_password",
    "poll_interval": 30000,
    "log_types": ["threat", "traffic", "event"]
  }
}
```

### MISP Threat Intelligence
```json
{
  "name": "MISP Threat Intel",
  "type": "threat_intel",
  "vendor": "misp",
  "config": {
    "endpoint": "https://misp.company.com",
    "api_key": "your_misp_key",
    "feed_type": "misp",
    "poll_interval": 300000,
    "published_only": true
  }
}
```

## SDK Examples

### Python SDK
```python
import requests

class CyberSOCClient:
    def __init__(self, base_url, token):
        self.base_url = base_url
        self.headers = {'Authorization': f'Bearer {token}'}
    
    def get_threats(self, severity=None):
        params = {'severity': severity} if severity else {}
        response = requests.get(
            f'{self.base_url}/api/threats',
            headers=self.headers,
            params=params
        )
        return response.json()
    
    def create_threat(self, threat_data):
        response = requests.post(
            f'{self.base_url}/api/threats',
            headers=self.headers,
            json=threat_data
        )
        return response.json()

# Usage
client = CyberSOCClient('http://localhost:3001', 'your_token')
threats = client.get_threats(severity='critical')
```

### JavaScript SDK
```javascript
class CyberSOCClient {
  constructor(baseUrl, token) {
    this.baseUrl = baseUrl;
    this.headers = {
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json'
    };
  }

  async getThreats(filters = {}) {
    const params = new URLSearchParams(filters);
    const response = await fetch(`${this.baseUrl}/api/threats?${params}`, {
      headers: this.headers
    });
    return response.json();
  }

  async createThreat(threatData) {
    const response = await fetch(`${this.baseUrl}/api/threats`, {
      method: 'POST',
      headers: this.headers,
      body: JSON.stringify(threatData)
    });
    return response.json();
  }
}

// Usage
const client = new CyberSOCClient('http://localhost:3001', 'your_token');
const threats = await client.getThreats({ severity: 'critical' });
```

## Monitoring & Health Checks

### Health Check Endpoint
```http
GET /health
```

**Response:**
```json
{
  "status": "healthy",
  "timestamp": "2024-01-15T14:23:45Z",
  "version": "1.0.0",
  "services": {
    "database": true,
    "redis": true,
    "elasticsearch": true
  }
}
```

### Metrics Endpoint (Prometheus)
```http
GET /metrics
```

## Security Considerations

1. **HTTPS Only**: All production traffic must use HTTPS
2. **API Key Rotation**: Rotate API keys every 90 days
3. **Input Validation**: All inputs are validated and sanitized
4. **SQL Injection Protection**: Parameterized queries used throughout
5. **XSS Protection**: Content Security Policy headers implemented
6. **Rate Limiting**: Prevents abuse and DoS attacks
7. **Audit Logging**: All API calls are logged for security monitoring

## Support & Contact

- **Documentation**: https://docs.cybersoc.company.com
- **Support Email**: support@cybersoc.company.com
- **GitHub Issues**: https://github.com/company/cybersoc/issues
- **Status Page**: https://status.cybersoc.company.com