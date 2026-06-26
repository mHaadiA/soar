import type {
  AuthUser,
  CorrelatedAlert,
  SecurityAlert,
  Incident,
  IncidentNote,
  IncidentStatusEvent,
  CloudResource,
  ComplianceAssessment,
  ComplianceControl,
  ComplianceEvidence,
  ComplianceFramework,
  GrcDashboard,
  JsonObject,
  HoneyPot,
  GeneratedReport,
  Integration,
  License,
  Role,
  JsonValue,
  Asset,
  AssetVulnerability,
  AssetBaselineDeviation,
  User,
  ExecutiveMetric,
  ThreatHunt,
  HuntingQuery,
  ForensicCase,
  ThreatEvent,
  ThreatIntelligence,
  ReportTemplate,
  ZeroTrustDevice,
  ZeroTrustPolicy,
} from '../types';

type ApiRow = Record<string, unknown>;
type ApiEnvelope = Record<string, unknown>;

const API_BASE_URL = (import.meta.env.VITE_API_URL || '/api').replace(/\/$/, '');

const threatEventSeverities = ['critical', 'high', 'medium', 'low'] as const;
const threatEventStatuses = ['active', 'investigating', 'resolved'] as const;
const assetTypes = ['server', 'workstation', 'network', 'database', 'application', 'cloud', 'container'] as const;
const assetStatuses = ['online', 'offline', 'compromised', 'maintenance'] as const;
const criticalities = ['critical', 'high', 'medium', 'low'] as const;
const honeypotTypes = ['web', 'ssh', 'database', 'file', 'email', 'iot', 'scada'] as const;
const honeypotStatuses = ['active', 'triggered', 'inactive'] as const;
const threatIntelTypes = ['ip', 'domain', 'hash', 'url', 'email'] as const;
const integrationTypes = ['edr', 'ndr', 'siem', 'syslog', 'firewall', 'waf', 'cloud', 'hci', 'threat_intel'] as const;
const integrationVendors = ['sangfor', 'fortinet', 'qradar', 'splunk', 'cisco', 'huawei', 'microsoft', 'aws', 'azure', 'gcp', 'custom'] as const;
const integrationStatuses = ['connected', 'disconnected', 'error'] as const;
const cloudResourceTypes = ['ec2', 'rds', 's3', 'lambda', 'ecs', 'eks', 'storage', 'network'] as const;
const cloudProviders = ['aws', 'azure', 'gcp', 'sangfor'] as const;
const cloudStatuses = ['running', 'stopped', 'terminated', 'error'] as const;
const complianceCategories = ['regulatory', 'industry', 'internal'] as const;
const policyTypes = ['device', 'user', 'network', 'application', 'data'] as const;
const deviceTypes = ['laptop', 'desktop', 'mobile', 'tablet', 'server'] as const;
const deviceStatuses = ['active', 'suspended', 'revoked'] as const;
const reportTypes = ['security', 'compliance', 'operational', 'executive', 'custom'] as const;
const fileFormats = ['pdf', 'html', 'json', 'csv', 'xlsx'] as const;
const huntStatuses = ['planning', 'active', 'completed', 'cancelled'] as const;
const huntPriorities = ['critical', 'high', 'medium', 'low'] as const;
const queryTypes = ['kql', 'spl', 'sql', 'sigma', 'yara'] as const;
const fpRates = ['low', 'medium', 'high'] as const;
const licenseTypes = ['enterprise', 'professional', 'standard', 'trial'] as const;
const licenseStatuses = ['active', 'expired', 'suspended', 'revoked'] as const;
const alertStatuses = ['active', 'investigating', 'acknowledged', 'resolved'] as const;
const incidentSeverities = ['critical', 'high', 'medium', 'low'] as const;
const incidentStatuses = ['open', 'investigating', 'contained', 'resolved'] as const;
const incidentSourceTypes = ['manual', 'correlated_alert', 'threat_event'] as const;
const vulnerabilitySeverities = ['critical', 'high', 'medium', 'low', 'informational'] as const;
const vulnerabilityStatuses = ['open', 'investigating', 'mitigated', 'resolved', 'accepted', 'false_positive'] as const;
const complianceEvidenceResults = ['pass', 'fail', 'partial', 'not_applicable'] as const;
const complianceVerificationTypes = ['asset_inventory', 'vulnerability_management', 'integration_health', 'syslog_ingestion', 'incident_response', 'manual'] as const;

function pickEnum<T extends string>(value: unknown, allowed: readonly T[], fallback: T): T {
  return allowed.includes(value as T) ? (value as T) : fallback;
}

function field(row: ApiRow, ...keys: string[]): unknown {
  for (const key of keys) {
    if (row[key] !== undefined) {
      return row[key];
    }
  }

  return undefined;
}

function normalizeAssetVulnerability(row: ApiRow): AssetVulnerability {
  return {
    id: normalizeString(field(row, 'id')),
    assetId: normalizeString(field(row, 'assetId', 'asset_id')),
    cve: normalizeString(field(row, 'cve')) || undefined,
    title: normalizeString(field(row, 'title')),
    severity: pickEnum(field(row, 'severity'), vulnerabilitySeverities, 'medium'),
    cvss: field(row, 'cvss') === null || field(row, 'cvss') === undefined ? undefined : normalizeNumber(field(row, 'cvss')),
    status: pickEnum(field(row, 'status'), vulnerabilityStatuses, 'open'),
    source: normalizeString(field(row, 'source')) || 'manual',
    evidence: normalizeString(field(row, 'evidence')) || undefined,
    remediation: normalizeString(field(row, 'remediation')) || undefined,
    detectedAt: normalizeDate(field(row, 'detectedAt', 'detected_at')),
    lastSeen: normalizeDate(field(row, 'lastSeen', 'last_seen'))
  };
}

function normalizeString(value: unknown, fallback = ''): string {
  return typeof value === 'string' ? value : value == null ? fallback : String(value);
}

function normalizeNumber(value: unknown, fallback = 0): number {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return value;
  }

  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

function normalizeDate(value: unknown, fallback = Date.now()): Date {
  if (value instanceof Date) {
    return value;
  }

  if (typeof value === 'string' || typeof value === 'number') {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? new Date(fallback) : date;
  }

  return new Date(fallback);
}

function normalizeOptionalDate(value: unknown): Date | undefined {
  if (value == null || value === '') {
    return undefined;
  }

  const date = normalizeDate(value, NaN);
  return Number.isNaN(date.getTime()) ? undefined : date;
}

function normalizeStringArray(value: unknown): string[] {
  if (!Array.isArray(value)) {
    return [];
  }

  return value.filter((item): item is string => typeof item === 'string');
}

function normalizeJsonArray(value: unknown): JsonValue[] {
  return Array.isArray(value) ? (value as JsonValue[]) : [];
}

function normalizeJsonObject(value: unknown): JsonObject {
  return value && typeof value === 'object' && !Array.isArray(value) ? (value as JsonObject) : {};
}

function normalizeIncidentNotes(value: unknown): IncidentNote[] {
  if (!Array.isArray(value)) {
    return [];
  }

  return value
    .map((item, index) => {
      if (!item || typeof item !== 'object' || Array.isArray(item)) {
        return null;
      }

      const note = item as Record<string, unknown>;
      const body = normalizeString(field(note, 'body'));
      if (!body) {
        return null;
      }

      return {
        id: normalizeString(field(note, 'id')) || `note-${Date.now()}-${index}`,
        body,
        author: normalizeString(field(note, 'author')) || 'SOC',
        createdAt: normalizeDate(field(note, 'createdAt', 'created_at'))
      };
    })
    .filter((item): item is IncidentNote => Boolean(item));
}

function normalizeIncidentStatusHistory(value: unknown): IncidentStatusEvent[] {
  if (!Array.isArray(value)) {
    return [];
  }

  return value
    .map((item, index) => {
      if (!item || typeof item !== 'object' || Array.isArray(item)) {
        return null;
      }

      const entry = item as Record<string, unknown>;
      const status = pickEnum(field(entry, 'status'), incidentStatuses, 'open');
      return {
        id: normalizeString(field(entry, 'id')) || `status-${Date.now()}-${index}`,
        status,
        label: normalizeString(field(entry, 'label')) || status,
        timestamp: normalizeDate(field(entry, 'timestamp')),
        actor: normalizeString(field(entry, 'actor')) || 'SOC',
        note: normalizeString(field(entry, 'note'))
      };
    })
    .filter((item): item is IncidentStatusEvent => Boolean(item));
}

function normalizeIncident(row: ApiRow): Incident {
  return {
    id: normalizeString(field(row, 'id')),
    incidentNumber: normalizeString(field(row, 'incidentNumber', 'incident_number')),
    title: normalizeString(field(row, 'title')),
    description: normalizeString(field(row, 'description')),
    severity: pickEnum(field(row, 'severity'), incidentSeverities, 'medium'),
    status: pickEnum(field(row, 'status'), incidentStatuses, 'open'),
    sourceType: pickEnum(field(row, 'sourceType', 'source_type'), incidentSourceTypes, 'manual'),
    sourceId: normalizeString(field(row, 'sourceId', 'source_id')) || undefined,
    owner: normalizeString(field(row, 'owner')) || undefined,
    assignedTo: normalizeString(field(row, 'assignedTo', 'assigned_to')) || undefined,
    tags: normalizeStringArray(field(row, 'tags')),
    context: normalizeJsonObject(field(row, 'context')),
    createdAt: normalizeDate(field(row, 'createdAt', 'created_at')),
    updatedAt: normalizeDate(field(row, 'updatedAt', 'updated_at')),
    closedAt: normalizeOptionalDate(field(row, 'closedAt', 'closed_at')),
    resolutionSummary: normalizeString(field(row, 'resolutionSummary', 'resolution_summary')) || undefined,
    dueAt: normalizeOptionalDate(field(row, 'dueAt', 'due_at')),
    notes: normalizeIncidentNotes(field(row, 'notes')),
    statusHistory: normalizeIncidentStatusHistory(field(row, 'statusHistory', 'status_history'))
  };
}

function getCookie(name: string): string {
  if (typeof document === 'undefined') {
    return '';
  }

  const prefix = `${name}=`;
  const match = document.cookie.split('; ').find((row) => row.startsWith(prefix));
  return match ? decodeURIComponent(match.slice(prefix.length)) : '';
}

// Legacy: tokens used to be stored in localStorage under three keys. We no longer
// write them; these helpers exist only to read/clear them during migration.
function readLegacyToken(): string {
  if (typeof window === 'undefined') {
    return '';
  }

  return (
    window.localStorage.getItem('cybersoc_token') ||
    window.localStorage.getItem('token') ||
    window.localStorage.getItem('authToken') ||
    ''
  );
}

function clearLegacyTokens() {
  if (typeof window === 'undefined') {
    return;
  }

  window.localStorage.removeItem('cybersoc_token');
  window.localStorage.removeItem('token');
  window.localStorage.removeItem('authToken');
}

function buildHeaders(extra: HeadersInit = {}): HeadersInit {
  // Auth travels in the HttpOnly cookie (sent via credentials: 'include').
  // We only attach the CSRF token; harmless on reads, required on mutations.
  const csrfToken = getCookie('csrf_token');

  return {
    Accept: 'application/json',
    ...(csrfToken ? { 'X-CSRF-Token': csrfToken } : {}),
    ...(extra as Record<string, string>),
  };
}

function clearAuthState() {
  if (typeof window === 'undefined') {
    return;
  }

  clearLegacyTokens();
  window.localStorage.removeItem('cybersoc_user');
  window.dispatchEvent(new Event('cybersoc-auth-change'));
}

async function fetchEnvelope(path: string): Promise<ApiEnvelope> {
  const response = await fetch(`${API_BASE_URL}${path}`, {
    credentials: 'include',
    headers: buildHeaders(),
  });

  if (response.status === 401) {
    clearAuthState();
    throw new Error('Session expired. Please sign in again.');
  }

  if (!response.ok) {
    throw new Error(`API request failed: ${response.status} ${response.statusText}`);
  }

  return response.json() as Promise<ApiEnvelope>;
}

async function requestJson(path: string, init: RequestInit = {}): Promise<ApiEnvelope> {
  const response = await fetch(`${API_BASE_URL}${path}`, {
    ...init,
    credentials: 'include',
    headers: buildHeaders(init.headers || {}),
  });

  if (response.status === 401) {
    clearAuthState();
    throw new Error('Session expired. Please sign in again.');
  }

  if (!response.ok) {
    throw new Error(`API request failed: ${response.status} ${response.statusText}`);
  }

  return response.json() as Promise<ApiEnvelope>;
}

function normalizeAuthUser(user: Record<string, unknown>): AuthUser {
  return {
    id: normalizeString(field(user, 'id')),
    email: normalizeString(field(user, 'email')),
    role: normalizeString(field(user, 'role')),
    name: normalizeString(field(user, 'name')),
    department: normalizeString(field(user, 'department')),
    title: normalizeString(field(user, 'title'))
  };
}

async function fetchRows(path: string, ...keys: string[]): Promise<ApiRow[]> {
  try {
    const envelope = await fetchEnvelope(path);
    const payload = [envelope.data, ...keys.map((key) => envelope[key])].find(Array.isArray);
    return Array.isArray(payload) ? (payload as ApiRow[]) : [];
  } catch (error) {
    console.error(`Error fetching ${path}:`, error);
    return [];
  }
}

export const api = {
  async login(email: string, password: string): Promise<{ token: string; user: AuthUser }> {
    const envelope = await requestJson('/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    const token = normalizeString(field(envelope as ApiRow, 'token'));
    const user = normalizeAuthUser(normalizeJsonObject(field(envelope as ApiRow, 'user')) as Record<string, unknown>);
    // The JWT is delivered in an HttpOnly cookie set by the server — nothing is
    // persisted client-side.

    return { token, user };
  },

  async logout(): Promise<void> {
    try {
      await requestJson('/auth/logout', { method: 'POST' });
    } catch {
      // Ignore network/CSRF errors — local state is cleared regardless.
    } finally {
      clearAuthState();
    }
  },

  // Restore an existing session from the HttpOnly cookie (returns null if none).
  async getSession(): Promise<AuthUser | null> {
    try {
      const response = await fetch(`${API_BASE_URL}/auth/me`, {
        credentials: 'include',
        headers: buildHeaders()
      });

      if (!response.ok) {
        return null;
      }

      const envelope = (await response.json()) as ApiEnvelope;
      const user = normalizeJsonObject(field(envelope as ApiRow, 'user')) as Record<string, unknown>;
      return field(user, 'id') ? normalizeAuthUser(user) : null;
    } catch {
      return null;
    }
  },

  // Migration: swap a legacy localStorage Bearer token for a cookie session.
  async exchangeLegacyToken(token: string): Promise<AuthUser | null> {
    try {
      const response = await fetch(`${API_BASE_URL}/auth/exchange`, {
        method: 'POST',
        credentials: 'include',
        headers: { Accept: 'application/json', Authorization: `Bearer ${token}` }
      });

      if (!response.ok) {
        return null;
      }

      const envelope = (await response.json()) as ApiEnvelope;
      const user = normalizeJsonObject(field(envelope as ApiRow, 'user')) as Record<string, unknown>;
      return field(user, 'id') ? normalizeAuthUser(user) : null;
    } catch {
      return null;
    }
  },

  // Session bootstrap used by the shell on load: try the cookie first, then
  // transparently migrate (and clear) any legacy localStorage token.
  async restoreSession(): Promise<AuthUser | null> {
    const existing = await this.getSession();
    if (existing) {
      clearLegacyTokens();
      return existing;
    }

    const legacy = readLegacyToken();
    if (legacy) {
      const migrated = await this.exchangeLegacyToken(legacy);
      clearLegacyTokens();
      if (migrated) {
        return migrated;
      }
    }

    return null;
  },

  async getThreatEvents(): Promise<ThreatEvent[]> {
    const data = await fetchRows('/threats', 'threats');

    return data.map((event: ApiRow) => ({
      id: normalizeString(field(event, 'id')),
      timestamp: normalizeDate(field(event, 'timestamp')),
      severity: pickEnum(field(event, 'severity'), threatEventSeverities, 'medium'),
      type: normalizeString(field(event, 'type')),
      source: normalizeString(field(event, 'source')),
      destination: normalizeString(field(event, 'destination')),
      description: normalizeString(field(event, 'description')),
      status: pickEnum(field(event, 'status'), threatEventStatuses, 'active'),
      indicators: normalizeStringArray(field(event, 'indicators'))
    }));
  },

  async getAlerts(): Promise<SecurityAlert[]> {
    const data = await fetchRows('/alerts', 'alerts');

    return data.map((alert: ApiRow) => ({
      id: normalizeString(field(alert, 'id')),
      title: normalizeString(field(alert, 'title')),
      severity: pickEnum(field(alert, 'severity'), threatEventSeverities, 'medium'),
      status: pickEnum(field(alert, 'status'), alertStatuses, 'active'),
      source: normalizeString(field(alert, 'source')),
      createdAt: normalizeDate(field(alert, 'createdAt', 'created_at')),
      description: normalizeString(field(alert, 'description'))
    }));
  },

  async getCorrelatedAlerts(): Promise<CorrelatedAlert[]> {
    const data = await fetchRows('/alerts/correlated', 'alerts');

    return data.map((alert: ApiRow) => ({
      id: normalizeString(field(alert, 'id')),
      type: normalizeString(field(alert, 'type')),
      severity: pickEnum(field(alert, 'severity'), threatEventSeverities, 'medium'),
      source: normalizeString(field(alert, 'source')),
      description: normalizeString(field(alert, 'description')),
      events: normalizeStringArray(field(alert, 'events')),
      confidence: normalizeNumber(field(alert, 'confidence')),
      status: pickEnum(field(alert, 'status'), ['active', 'investigating', 'resolved'] as const, 'active'),
      createdAt: normalizeDate(field(alert, 'createdAt', 'created_at')),
      updatedAt: normalizeDate(field(alert, 'updatedAt', 'updated_at'))
    }));
  },

  async getIncidents(): Promise<Incident[]> {
    const data = await fetchRows('/incidents', 'incidents');

    return data.map((incident: ApiRow) => normalizeIncident(incident));
  },

  async getAssets(): Promise<Asset[]> {
    const data = await fetchRows('/assets', 'assets');

    return data.map((asset: ApiRow) => ({
      id: normalizeString(field(asset, 'id')),
      name: normalizeString(field(asset, 'name')),
      type: pickEnum(field(asset, 'type'), assetTypes, 'server'),
      ip: normalizeString(field(asset, 'ip')),
      status: pickEnum(field(asset, 'status'), assetStatuses, 'offline'),
      riskScore: normalizeNumber(field(asset, 'riskScore', 'risk_score')),
      lastSeen: normalizeDate(field(asset, 'lastSeen', 'last_seen')),
      os: normalizeString(field(asset, 'os')),
      location: normalizeString(field(asset, 'location')),
      owner: normalizeString(field(asset, 'owner')),
      criticality: pickEnum(field(asset, 'criticality'), criticalities, 'medium'),
      vulnerabilities: normalizeNumber(field(asset, 'vulnerabilities'))
    }));
  },

  async getAssetVulnerabilities(assetId?: string): Promise<AssetVulnerability[]> {
    const path = assetId ? `/assets/${encodeURIComponent(assetId)}/vulnerabilities` : '/assets/vulnerabilities';
    const envelope = await fetchEnvelope(path);
    const vulnerabilities = (envelope.vulnerabilities || envelope.data || []) as ApiRow[];

    return vulnerabilities.map((row) => normalizeAssetVulnerability(row));
  },

  async createAssetVulnerability(assetId: string, input: {
    title: string;
    severity?: AssetVulnerability['severity'];
    status?: AssetVulnerability['status'];
    cve?: string;
    cvss?: number;
    source?: string;
    evidence?: string;
    remediation?: string;
  }): Promise<AssetVulnerability> {
    const envelope = await requestJson(`/assets/${encodeURIComponent(assetId)}/vulnerabilities`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.vulnerability ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return normalizeAssetVulnerability(row as ApiRow);
  },

  async runAssetAutomation(assetIds?: string[]): Promise<{ scannedAssets: number; vulnerabilitiesCreated: number; deviationsDetected: number; timestamp: string }> {
    const envelope = await requestJson('/assets/automation/run', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(assetIds?.length ? { assetIds } : {})
    });

    return {
      scannedAssets: normalizeNumber(envelope.scannedAssets),
      vulnerabilitiesCreated: normalizeNumber(envelope.vulnerabilitiesCreated),
      deviationsDetected: normalizeNumber(envelope.deviationsDetected),
      timestamp: normalizeString(envelope.timestamp)
    };
  },

  async getAssetBaselineDeviations(): Promise<AssetBaselineDeviation[]> {
    const envelope = await fetchEnvelope('/assets/baseline/deviations');
    const rows = (envelope.deviations || envelope.data || []) as ApiRow[];
    return rows.map((row) => ({
      id: normalizeString(field(row, 'id')),
      assetId: normalizeString(field(row, 'assetId', 'asset_id')),
      severity: pickEnum(field(row, 'severity'), ['critical', 'high', 'medium', 'low'] as const, 'medium'),
      anomalyScore: normalizeNumber(field(row, 'anomalyScore', 'anomaly_score')),
      summary: normalizeString(field(row, 'summary')),
      status: pickEnum(field(row, 'status'), ['open', 'resolved'] as const, 'open'),
      detectedAt: normalizeDate(field(row, 'detectedAt', 'detected_at')),
      resolvedAt: normalizeOptionalDate(field(row, 'resolvedAt', 'resolved_at')),
      details: normalizeJsonObject(field(row, 'details'))
    }));
  },

  async createAsset(input: {
    name: string;
    ip: string;
    type?: Asset['type'];
    owner?: string;
    location?: string;
    os?: string;
    criticality?: Asset['criticality'];
    status?: Asset['status'];
    vulnerabilities?: number;
  }): Promise<Asset> {
    const envelope = await requestJson('/assets', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.asset ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return {
      id: normalizeString(field(row as ApiRow, 'id')),
      name: normalizeString(field(row as ApiRow, 'name')),
      type: pickEnum(field(row as ApiRow, 'type'), assetTypes, 'server'),
      ip: normalizeString(field(row as ApiRow, 'ip')),
      status: pickEnum(field(row as ApiRow, 'status'), assetStatuses, 'online'),
      riskScore: normalizeNumber(field(row as ApiRow, 'riskScore', 'risk_score')),
      lastSeen: normalizeDate(field(row as ApiRow, 'lastSeen', 'last_seen')),
      os: normalizeString(field(row as ApiRow, 'os')),
      location: normalizeString(field(row as ApiRow, 'location')),
      owner: normalizeString(field(row as ApiRow, 'owner')),
      criticality: pickEnum(field(row as ApiRow, 'criticality'), criticalities, 'medium'),
      vulnerabilities: normalizeNumber(field(row as ApiRow, 'vulnerabilities'))
    };
  },

  async scanAssets(input: {
    subnet: string;
    ports?: number[] | string;
    mode?: 'tcp' | 'icmp' | 'hybrid';
    createAssets?: boolean;
    owner?: string;
    location?: string;
    os?: string;
    criticality?: Asset['criticality'];
    type?: Asset['type'];
  }): Promise<{
    subnet: string;
    mode: 'tcp' | 'icmp' | 'hybrid';
    scannedHosts: number;
    discoveredHosts: number;
    ports: number[];
    results: Array<{
      host: string;
      alive: boolean;
      hostname: string | null;
      openPorts: number[];
    }>;
    assets: Asset[];
  }> {
    const envelope = await requestJson('/assets/scan', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const results = Array.isArray(envelope.results) ? envelope.results : [];
    const assets = Array.isArray(envelope.assets) ? envelope.assets.map((asset: ApiRow) => ({
      id: normalizeString(field(asset, 'id')),
      name: normalizeString(field(asset, 'name')),
      type: pickEnum(field(asset, 'type'), assetTypes, 'server'),
      ip: normalizeString(field(asset, 'ip')),
      status: pickEnum(field(asset, 'status'), assetStatuses, 'online'),
      riskScore: normalizeNumber(field(asset, 'riskScore', 'risk_score')),
      lastSeen: normalizeDate(field(asset, 'lastSeen', 'last_seen')),
      os: normalizeString(field(asset, 'os')),
      location: normalizeString(field(asset, 'location')),
      owner: normalizeString(field(asset, 'owner')),
      criticality: pickEnum(field(asset, 'criticality'), criticalities, 'medium'),
      vulnerabilities: normalizeNumber(field(asset, 'vulnerabilities')),
      config: normalizeJsonObject(field(asset, 'config'))
    })) : [];

    return {
      subnet: normalizeString(field(envelope as ApiRow, 'subnet'), input.subnet),
      mode: normalizeString(field(envelope as ApiRow, 'mode'), input.mode || 'tcp') as 'tcp' | 'icmp' | 'hybrid',
      scannedHosts: normalizeNumber(field(envelope as ApiRow, 'scannedHosts', 'scanned_hosts')),
      discoveredHosts: normalizeNumber(field(envelope as ApiRow, 'discoveredHosts', 'discovered_hosts')),
      ports: Array.isArray(envelope.ports) ? envelope.ports.map((port) => Number(port)).filter((port) => Number.isInteger(port)) : [],
      results: results.map((result: ApiRow) => ({
        host: normalizeString(field(result, 'host')),
        alive: Boolean(field(result, 'alive')),
        hostname: field(result, 'hostname') == null ? null : normalizeString(field(result, 'hostname')),
        openPorts: Array.isArray(field(result, 'openPorts', 'open_ports'))
          ? (field(result, 'openPorts', 'open_ports') as unknown[]).map((port) => Number(port)).filter((port) => Number.isInteger(port))
          : []
      })),
      assets
    };
  },

  async getHoneypots(): Promise<HoneyPot[]> {
    const data = await fetchRows('/honeypots', 'honeypots');

    return data.map((hp: ApiRow) => ({
      id: normalizeString(field(hp, 'id')),
      name: normalizeString(field(hp, 'name')),
      type: pickEnum(field(hp, 'type'), honeypotTypes, 'web'),
      status: pickEnum(field(hp, 'status'), honeypotStatuses, 'inactive'),
      interactions: normalizeNumber(field(hp, 'interactions')),
      lastActivity: normalizeDate(field(hp, 'lastActivity', 'last_activity')),
      location: {
        x: normalizeNumber((field(hp, 'location') as ApiRow | undefined)?.x ?? field(hp, 'location_x')),
        y: normalizeNumber((field(hp, 'location') as ApiRow | undefined)?.y ?? field(hp, 'location_y')),
        z: normalizeNumber((field(hp, 'location') as ApiRow | undefined)?.z ?? field(hp, 'location_z'))
      },
      attackers: normalizeStringArray(field(hp, 'attackers')),
      techniques: normalizeStringArray(field(hp, 'techniques'))
    }));
  },

  async getThreatIntelligence(): Promise<ThreatIntelligence[]> {
    const data = await fetchRows('/intelligence', 'intelligence');

    return data.map((ti: ApiRow) => ({
      id: normalizeString(field(ti, 'id')),
      ioc: normalizeString(field(ti, 'ioc')),
      type: pickEnum(field(ti, 'type'), threatIntelTypes, 'ip'),
      confidence: normalizeNumber(field(ti, 'confidence')),
      severity: pickEnum(field(ti, 'severity'), threatEventSeverities, 'medium'),
      source: normalizeString(field(ti, 'source')),
      firstSeen: normalizeDate(field(ti, 'firstSeen', 'first_seen')),
      lastSeen: normalizeDate(field(ti, 'lastSeen', 'last_seen')),
      tags: normalizeStringArray(field(ti, 'tags')),
      campaign: normalizeString(field(ti, 'campaign')),
      attribution: normalizeString(field(ti, 'attribution'))
    }));
  },

  async getIntegrations(): Promise<Integration[]> {
    const data = await fetchRows('/integrations', 'integrations');

    return data.map((integration: ApiRow) => ({
      id: normalizeString(field(integration, 'id')),
      name: normalizeString(field(integration, 'name')),
      type: pickEnum(field(integration, 'type'), integrationTypes, 'siem'),
      vendor: pickEnum(field(integration, 'vendor'), integrationVendors, 'custom'),
      status: pickEnum(field(integration, 'status'), integrationStatuses, 'disconnected'),
      lastSync: normalizeDate(field(integration, 'lastSync', 'last_sync')),
      eventsReceived: normalizeNumber(field(integration, 'eventsReceived', 'events_received')),
      healthScore: normalizeNumber(field(integration, 'healthScore', 'health_score')),
      pollInterval: normalizeNumber(field(integration, 'pollInterval', 'poll_interval'), 60000),
      config: normalizeJsonObject(field(integration, 'config'))
    }));
  },

  async createIntegration(input: {
    name: string;
    type: Integration['type'];
    vendor: Integration['vendor'];
    config: JsonValue | Record<string, unknown>;
    poll_interval?: number;
  }): Promise<Integration> {
    const envelope = await requestJson('/integrations', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.integration ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return {
      id: normalizeString(field(row as ApiRow, 'id')),
      name: normalizeString(field(row as ApiRow, 'name')),
      type: pickEnum(field(row as ApiRow, 'type'), integrationTypes, 'siem'),
      vendor: pickEnum(field(row as ApiRow, 'vendor'), integrationVendors, 'custom'),
      status: pickEnum(field(row as ApiRow, 'status'), integrationStatuses, 'disconnected'),
      lastSync: normalizeDate(field(row as ApiRow, 'lastSync', 'last_sync')),
      eventsReceived: normalizeNumber(field(row as ApiRow, 'eventsReceived', 'events_received')),
      healthScore: normalizeNumber(field(row as ApiRow, 'healthScore', 'health_score')),
      pollInterval: normalizeNumber(field(row as ApiRow, 'pollInterval', 'poll_interval'), 60000),
      config: normalizeJsonObject(field(row as ApiRow, 'config'))
    };
  },

  async updateIntegration(id: string, input: {
    name?: string;
    type?: Integration['type'];
    vendor?: Integration['vendor'];
    config?: JsonValue | Record<string, unknown>;
    poll_interval?: number;
    status?: Integration['status'];
  }): Promise<Integration> {
    const envelope = await requestJson(`/integrations/${encodeURIComponent(id)}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.integration ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return {
      id: normalizeString(field(row as ApiRow, 'id')),
      name: normalizeString(field(row as ApiRow, 'name')),
      type: pickEnum(field(row as ApiRow, 'type'), integrationTypes, 'siem'),
      vendor: pickEnum(field(row as ApiRow, 'vendor'), integrationVendors, 'custom'),
      status: pickEnum(field(row as ApiRow, 'status'), integrationStatuses, 'disconnected'),
      lastSync: normalizeDate(field(row as ApiRow, 'lastSync', 'last_sync')),
      eventsReceived: normalizeNumber(field(row as ApiRow, 'eventsReceived', 'events_received')),
      healthScore: normalizeNumber(field(row as ApiRow, 'healthScore', 'health_score')),
      pollInterval: normalizeNumber(field(row as ApiRow, 'pollInterval', 'poll_interval'), 60000),
      config: normalizeJsonObject(field(row as ApiRow, 'config'))
    };
  },

  async deleteIntegration(id: string): Promise<void> {
    await requestJson(`/integrations/${encodeURIComponent(id)}`, {
      method: 'DELETE'
    });
  },

  async testIntegration(id: string): Promise<{ success: boolean; message: string }> {
    const envelope = await requestJson(`/integrations/${encodeURIComponent(id)}/test`, {
      method: 'POST'
    });

    return {
      success: Boolean(envelope.success),
      message: normalizeString(field(envelope as ApiRow, 'message'), 'Connection successful')
    };
  },

  async syncIntegration(id: string): Promise<{ success: boolean; message: string }> {
    const envelope = await requestJson(`/integrations/${encodeURIComponent(id)}/sync`, {
      method: 'POST'
    });

    return {
      success: Boolean(envelope.success),
      message: normalizeString(field(envelope as ApiRow, 'message'), 'Manual sync completed')
    };
  },

  async sendTestSyslog(id: string): Promise<{ success: boolean; message: string; event?: ApiRow }> {
    const envelope = await requestJson(`/integrations/${encodeURIComponent(id)}/test-syslog`, {
      method: 'POST'
    });

    return {
      success: Boolean(envelope.success),
      message: normalizeString(field(envelope as ApiRow, 'message'), 'Synthetic syslog event sent'),
      event: normalizeJsonObject(field(envelope as ApiRow, 'event')) as ApiRow
    };
  },

  async createIncident(input: {
    title: string;
    description: string;
    severity?: Incident['severity'];
    status?: Incident['status'];
    source_type?: Incident['sourceType'];
    source_id?: string;
    owner?: string;
    assigned_to?: string;
    tags?: string[];
    context?: JsonObject;
  }): Promise<Incident> {
    const envelope = await requestJson('/incidents', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.incident ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return normalizeIncident(row as ApiRow);
  },

  async updateIncidentStatus(id: string, status: Incident['status']): Promise<Incident> {
    const envelope = await requestJson(`/incidents/${encodeURIComponent(id)}/status`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({ status })
    });

    const payload = envelope.data ?? envelope.incident ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return normalizeIncident(row as ApiRow);
  },

  async updateIncident(
    id: string,
    input: Partial<Pick<Incident, 'title' | 'description' | 'severity' | 'status' | 'sourceType' | 'sourceId' | 'owner' | 'assignedTo' | 'tags' | 'context' | 'resolutionSummary'>> & {
      dueAt?: Date | string | null;
    }
  ): Promise<Incident> {
    const envelope = await requestJson(`/incidents/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        title: input.title,
        description: input.description,
        severity: input.severity,
        status: input.status,
        source_type: input.sourceType,
        source_id: input.sourceId,
        owner: input.owner,
        assigned_to: input.assignedTo,
        tags: input.tags,
        context: input.context,
        resolution_summary: input.resolutionSummary,
        due_at: input.dueAt
      })
    });

    const payload = envelope.data ?? envelope.incident ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return normalizeIncident(row as ApiRow);
  },

  async addIncidentNote(id: string, note: { body: string; author?: string }): Promise<Incident> {
    const envelope = await requestJson(`/incidents/${encodeURIComponent(id)}/notes`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(note)
    });

    const payload = envelope.data ?? envelope.incident ?? envelope;
    const row = Array.isArray(payload) ? payload[0] : payload;

    return normalizeIncident(row as ApiRow);
  },

  async getCloudResources(): Promise<CloudResource[]> {
    const data = await fetchRows('/cloud/resources', 'resources');

    return data.map((resource: ApiRow) => ({
      id: normalizeString(field(resource, 'id')),
      name: normalizeString(field(resource, 'name')),
      type: pickEnum(field(resource, 'type'), cloudResourceTypes, 'ec2'),
      provider: pickEnum(field(resource, 'provider'), cloudProviders, 'aws'),
      region: normalizeString(field(resource, 'region')),
      status: pickEnum(field(resource, 'status'), cloudStatuses, 'stopped'),
      securityScore: normalizeNumber(field(resource, 'securityScore', 'security_score')),
      compliance: normalizeJsonArray(field(resource, 'compliance')),
      tags: normalizeStringArray(field(resource, 'tags'))
    }));
  },

  async getUsers(): Promise<User[]> {
    const data = await fetchRows('/users', 'users');

    return data.map((user: ApiRow) => ({
      id: normalizeString(field(user, 'id')),
      email: normalizeString(field(user, 'email')),
      fullName: normalizeString(field(user, 'fullName', 'full_name')),
      department: normalizeString(field(user, 'department')),
      title: normalizeString(field(user, 'title')),
      phone: normalizeString(field(user, 'phone')),
      status: pickEnum(field(user, 'status'), ['active', 'inactive', 'locked'] as const, 'active'),
      lastLogin: normalizeOptionalDate(field(user, 'lastLogin', 'last_login')),
      createdAt: normalizeDate(field(user, 'createdAt', 'created_at')),
      updatedAt: normalizeDate(field(user, 'updatedAt', 'updated_at'))
    }));
  },

  async createUser(input: {
    email: string;
    password: string;
    fullName?: string;
    department?: string;
    title?: string;
    role?: string;
    status?: User['status'];
  }): Promise<User> {
    const envelope = await requestJson('/users', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.user ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      email: normalizeString(field(row, 'email')),
      fullName: normalizeString(field(row, 'fullName', 'full_name')),
      department: normalizeString(field(row, 'department')),
      title: normalizeString(field(row, 'title')),
      phone: normalizeString(field(row, 'phone')),
      status: pickEnum(field(row, 'status'), ['active', 'inactive', 'locked'] as const, 'active'),
      lastLogin: normalizeOptionalDate(field(row, 'lastLogin', 'last_login')),
      createdAt: normalizeDate(field(row, 'createdAt', 'created_at')),
      updatedAt: normalizeDate(field(row, 'updatedAt', 'updated_at'))
    };
  },

  async getRoles(): Promise<Role[]> {
    const data = await fetchRows('/roles', 'roles');

    return data.map((role: ApiRow) => ({
      id: normalizeString(field(role, 'id')),
      roleName: normalizeString(field(role, 'roleName', 'role_name')),
      description: normalizeString(field(role, 'description')),
      isSystemRole: Boolean(field(role, 'isSystemRole', 'is_system_role')),
      createdAt: normalizeDate(field(role, 'createdAt', 'created_at'))
    }));
  },

  async getGrcDashboard(): Promise<GrcDashboard> {
    const envelope = await fetchEnvelope('/grc/details');
    return {
      success: envelope.success !== false,
      metadata: (envelope.metadata || { source: 'degraded', warnings: ['Backend unavailable'], degraded: true }) as GrcDashboard['metadata'],
      summary: normalizeJsonObject(envelope.summary),
      frameworks: ((envelope.frameworks || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      controls: ((envelope.controls || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      evidence: ((envelope.evidence || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      findings: ((envelope.findings || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      remediation: ((envelope.remediation || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      risk_register: ((envelope.risk_register || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      reports: ((envelope.reports || []) as ApiRow[]).map((item) => normalizeJsonObject(item)),
      wazuh: normalizeJsonObject(envelope.wazuh)
    };
  },

  async runGrcAssessment(controlId?: string): Promise<ApiEnvelope> {
    return requestJson(controlId ? `/grc/assess/${encodeURIComponent(controlId)}` : '/grc/assess', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({})
    });
  },

  async getGrcWazuhDiagnostics(): Promise<ApiEnvelope> {
    return fetchEnvelope('/grc/wazuh-diagnostics');
  },

  async getCompliance(): Promise<{ frameworks: ComplianceFramework[]; controls: ComplianceControl[]; assessments: ComplianceAssessment[]; evidence: ComplianceEvidence[] }> {
    const envelope = await fetchEnvelope('/compliance/frameworks');
    const frameworks = (envelope.frameworks || envelope.data || []) as ApiRow[];
    const controls = (envelope.controls || []) as ApiRow[];
    const assessments = (envelope.assessments || []) as ApiRow[];
    const evidence = (envelope.evidence || []) as ApiRow[];

    return {
      frameworks: (frameworks || []).map((framework: ApiRow) => ({
        id: normalizeString(field(framework, 'id')),
        frameworkName: normalizeString(field(framework, 'frameworkName', 'framework_name')),
        frameworkCode: normalizeString(field(framework, 'frameworkCode', 'framework_code')),
        version: normalizeString(field(framework, 'version')),
        description: normalizeString(field(framework, 'description')),
        authority: normalizeString(field(framework, 'authority')),
        category: pickEnum(field(framework, 'category'), complianceCategories, 'industry'),
        enabled: Boolean(field(framework, 'enabled')),
        controlsCount: normalizeNumber(field(framework, 'controlsCount', 'controls_count')),
        lastAssessment: normalizeOptionalDate(field(framework, 'lastAssessment', 'last_assessment'))
      })),
      controls: (controls || []).map((control: ApiRow) => ({
        id: normalizeString(field(control, 'id')),
        frameworkId: normalizeString(field(control, 'frameworkId', 'framework_id')),
        controlId: normalizeString(field(control, 'controlId', 'control_id')),
        controlName: normalizeString(field(control, 'controlName', 'control_name')),
        description: normalizeString(field(control, 'description')),
        category: normalizeString(field(control, 'category')),
        verificationType: pickEnum(field(control, 'verificationType', 'verification_type'), complianceVerificationTypes, 'manual'),
        implementationGuidance: normalizeString(field(control, 'implementationGuidance', 'implementation_guidance')),
        testingProcedures: normalizeString(field(control, 'testingProcedures', 'testing_procedures')),
        required: field(control, 'required') !== false,
        automated: Boolean(field(control, 'automated')),
        enabled: field(control, 'enabled') !== false
      })),
      assessments: (assessments || []).map((assessment: ApiRow) => ({
        id: normalizeString(field(assessment, 'id')),
        frameworkId: normalizeString(field(assessment, 'frameworkId', 'framework_id')),
        controlId: normalizeString(field(assessment, 'controlId', 'control_id')),
        assessmentDate: normalizeDate(field(assessment, 'assessmentDate', 'assessment_date')),
        assessorId: normalizeString(field(assessment, 'assessorId', 'assessor_id')),
        status: pickEnum(field(assessment, 'status'), ['compliant', 'non_compliant', 'partial', 'not_applicable'] as const, 'partial'),
        score: normalizeNumber(field(assessment, 'score')),
        findings: normalizeString(field(assessment, 'findings')),
        remediationPlan: normalizeString(field(assessment, 'remediationPlan', 'remediation_plan')),
        nextAssessmentDate: normalizeDate(field(assessment, 'nextAssessmentDate', 'next_assessment_date'))
      })),
      evidence: (evidence || []).map((item: ApiRow) => ({
        id: normalizeString(field(item, 'id')),
        frameworkId: normalizeString(field(item, 'frameworkId', 'framework_id')),
        controlId: normalizeString(field(item, 'controlId', 'control_id')),
        sourceType: normalizeString(field(item, 'sourceType', 'source_type')),
        sourceId: normalizeString(field(item, 'sourceId', 'source_id')) || undefined,
        result: pickEnum(field(item, 'result'), complianceEvidenceResults, 'partial'),
        summary: normalizeString(field(item, 'summary')),
        details: normalizeJsonObject(field(item, 'details')),
        collectedAt: normalizeDate(field(item, 'collectedAt', 'collected_at'))
      }))
    };
  },

  async createComplianceFramework(input: {
    frameworkName: string;
    frameworkCode: string;
    version?: string;
    description?: string;
    authority?: string;
    category?: ComplianceFramework['category'];
    enabled?: boolean;
  }): Promise<ComplianceFramework> {
    const envelope = await requestJson('/compliance/frameworks', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.framework ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      frameworkName: normalizeString(field(row, 'frameworkName', 'framework_name')),
      frameworkCode: normalizeString(field(row, 'frameworkCode', 'framework_code')),
      version: normalizeString(field(row, 'version')),
      description: normalizeString(field(row, 'description')),
      authority: normalizeString(field(row, 'authority')),
      category: pickEnum(field(row, 'category'), complianceCategories, 'industry'),
      enabled: Boolean(field(row, 'enabled')),
      controlsCount: normalizeNumber(field(row, 'controlsCount', 'controls_count')),
      lastAssessment: normalizeOptionalDate(field(row, 'lastAssessment', 'last_assessment'))
    };
  },

  async createComplianceControl(input: {
    frameworkId: string;
    controlId: string;
    controlName: string;
    description?: string;
    category?: string;
    verificationType?: ComplianceControl['verificationType'];
    implementationGuidance?: string;
    testingProcedures?: string;
    required?: boolean;
    automated?: boolean;
    enabled?: boolean;
  }): Promise<ComplianceControl> {
    const envelope = await requestJson('/compliance/controls', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.control ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      frameworkId: normalizeString(field(row, 'frameworkId', 'framework_id')),
      controlId: normalizeString(field(row, 'controlId', 'control_id')),
      controlName: normalizeString(field(row, 'controlName', 'control_name')),
      description: normalizeString(field(row, 'description')),
      category: normalizeString(field(row, 'category')),
      verificationType: pickEnum(field(row, 'verificationType', 'verification_type'), complianceVerificationTypes, 'manual'),
      implementationGuidance: normalizeString(field(row, 'implementationGuidance', 'implementation_guidance')),
      testingProcedures: normalizeString(field(row, 'testingProcedures', 'testing_procedures')),
      required: field(row, 'required') !== false,
      automated: Boolean(field(row, 'automated')),
      enabled: field(row, 'enabled') !== false
    };
  },

  async runComplianceVerification(frameworkId?: string): Promise<{ controlsVerified: number; assessments: ComplianceAssessment[]; evidence: ComplianceEvidence[]; message: string }> {
    const envelope = await requestJson('/compliance/verify', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(frameworkId ? { frameworkId } : {})
    });

    const assessments = ((envelope.assessments || []) as ApiRow[]).map((assessment) => ({
      id: normalizeString(field(assessment, 'id')),
      frameworkId: normalizeString(field(assessment, 'frameworkId', 'framework_id')),
      controlId: normalizeString(field(assessment, 'controlId', 'control_id')),
      assessmentDate: normalizeDate(field(assessment, 'assessmentDate', 'assessment_date')),
      assessorId: normalizeString(field(assessment, 'assessorId', 'assessor_id')),
      status: pickEnum(field(assessment, 'status'), ['compliant', 'non_compliant', 'partial', 'not_applicable'] as const, 'partial'),
      score: normalizeNumber(field(assessment, 'score')),
      findings: normalizeString(field(assessment, 'findings')),
      remediationPlan: normalizeString(field(assessment, 'remediationPlan', 'remediation_plan')),
      nextAssessmentDate: normalizeDate(field(assessment, 'nextAssessmentDate', 'next_assessment_date'))
    }));

    const evidence = ((envelope.evidence || []) as ApiRow[]).map((item) => ({
      id: normalizeString(field(item, 'id')),
      frameworkId: normalizeString(field(item, 'frameworkId', 'framework_id')),
      controlId: normalizeString(field(item, 'controlId', 'control_id')),
      sourceType: normalizeString(field(item, 'sourceType', 'source_type')),
      sourceId: normalizeString(field(item, 'sourceId', 'source_id')) || undefined,
      result: pickEnum(field(item, 'result'), complianceEvidenceResults, 'partial'),
      summary: normalizeString(field(item, 'summary')),
      details: normalizeJsonObject(field(item, 'details')),
      collectedAt: normalizeDate(field(item, 'collectedAt', 'collected_at'))
    }));

    return {
      controlsVerified: normalizeNumber(envelope.controlsVerified),
      assessments,
      evidence,
      message: normalizeString(envelope.message)
    };
  },

  async getZeroTrust(): Promise<{ policies: ZeroTrustPolicy[]; devices: ZeroTrustDevice[] }> {
    const envelope = await fetchEnvelope('/zero-trust');
    const payload = (envelope.data && typeof envelope.data === 'object' ? envelope.data : {}) as ApiEnvelope;
    const policies = (envelope.policies || payload.policies || []) as ApiRow[];
    const devices = (envelope.devices || payload.devices || []) as ApiRow[];

    return {
      policies: (policies || []).map((policy: ApiRow) => ({
        id: normalizeString(field(policy, 'id')),
        name: normalizeString(field(policy, 'name')),
        description: normalizeString(field(policy, 'description')),
        policyType: pickEnum(field(policy, 'policyType', 'policy_type'), policyTypes, 'user'),
        conditions: normalizeJsonObject(field(policy, 'conditions')),
        actions: normalizeJsonObject(field(policy, 'actions')),
        trustScoreThreshold: normalizeNumber(field(policy, 'trustScoreThreshold', 'trust_score_threshold')),
        enabled: Boolean(field(policy, 'enabled')),
        createdAt: normalizeDate(field(policy, 'createdAt', 'created_at'))
      })),
      devices: (devices || []).map((device: ApiRow) => ({
        id: normalizeString(field(device, 'id')),
        deviceId: normalizeString(field(device, 'deviceId', 'device_id')),
        userId: normalizeString(field(device, 'userId', 'user_id')),
        deviceName: normalizeString(field(device, 'deviceName', 'device_name')),
        deviceType: pickEnum(field(device, 'deviceType', 'device_type'), deviceTypes, 'laptop'),
        os: normalizeString(field(device, 'os')),
        trustScore: normalizeNumber(field(device, 'trustScore', 'trust_score')),
        lastVerification: normalizeOptionalDate(field(device, 'lastVerification', 'last_verification')),
        registeredAt: normalizeDate(field(device, 'registeredAt', 'registered_at')),
        status: pickEnum(field(device, 'status'), deviceStatuses, 'active')
      }))
    };
  },

  async createZeroTrustPolicy(input: {
    name: string;
    description?: string;
    policyType?: ZeroTrustPolicy['policyType'];
    trustScoreThreshold?: number;
    enabled?: boolean;
    conditions?: JsonObject;
    actions?: JsonObject;
  }): Promise<ZeroTrustPolicy> {
    const envelope = await requestJson('/zero-trust/policies', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.policy ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      name: normalizeString(field(row, 'name')),
      description: normalizeString(field(row, 'description')),
      policyType: pickEnum(field(row, 'policyType', 'policy_type'), policyTypes, 'user'),
      conditions: normalizeJsonObject(field(row, 'conditions')),
      actions: normalizeJsonObject(field(row, 'actions')),
      trustScoreThreshold: normalizeNumber(field(row, 'trustScoreThreshold', 'trust_score_threshold')),
      enabled: Boolean(field(row, 'enabled')),
      createdAt: normalizeDate(field(row, 'createdAt', 'created_at'))
    };
  },

  async getExecutiveMetrics(): Promise<ExecutiveMetric[]> {
    const envelope = await fetchEnvelope('/executive/metrics');
    const data = (envelope.metrics || envelope.data || []) as ApiRow[];

    return (data || []).map((metric: ApiRow) => ({
      id: normalizeString(field(metric, 'id')),
      metricName: normalizeString(field(metric, 'metricName', 'metric_name')),
      metricType: pickEnum(field(metric, 'metricType', 'metric_type'), ['security', 'compliance', 'operational', 'financial'] as const, 'operational'),
      value: normalizeNumber(field(metric, 'value')),
      targetValue: normalizeNumber(field(metric, 'targetValue', 'target_value')),
      unit: normalizeString(field(metric, 'unit')),
      trend: pickEnum(field(metric, 'trend'), ['up', 'down', 'stable'] as const, 'stable'),
      periodStart: normalizeDate(field(metric, 'periodStart', 'period_start')),
      periodEnd: normalizeDate(field(metric, 'periodEnd', 'period_end'))
    }));
  },

  async getThreatHunting(): Promise<{ hunts: ThreatHunt[]; queries: HuntingQuery[] }> {
    const envelope = await fetchEnvelope('/threat-hunting');
    const payload = (envelope.data && typeof envelope.data === 'object' ? envelope.data : {}) as ApiEnvelope;
    const hunts = (envelope.hunts || payload.hunts || []) as ApiRow[];
    const queries = (envelope.queries || payload.queries || []) as ApiRow[];

    return {
      hunts: (hunts || []).map((hunt: ApiRow) => ({
        id: normalizeString(field(hunt, 'id')),
        huntName: normalizeString(field(hunt, 'huntName', 'hunt_name')),
        description: normalizeString(field(hunt, 'description')),
        hypothesis: normalizeString(field(hunt, 'hypothesis')),
        status: pickEnum(field(hunt, 'status'), huntStatuses, 'planning'),
        priority: pickEnum(field(hunt, 'priority'), huntPriorities, 'medium'),
        startedAt: normalizeDate(field(hunt, 'startedAt', 'started_at')),
        completedAt: normalizeOptionalDate(field(hunt, 'completedAt', 'completed_at')),
        hunterId: normalizeString(field(hunt, 'hunterId', 'hunter_id')),
        findingsCount: normalizeNumber(field(hunt, 'findingsCount', 'findings_count')),
        queriesExecuted: normalizeNumber(field(hunt, 'queriesExecuted', 'queries_executed'))
      })),
      queries: (queries || []).map((query: ApiRow) => ({
        id: normalizeString(field(query, 'id')),
        queryName: normalizeString(field(query, 'queryName', 'query_name')),
        description: normalizeString(field(query, 'description')),
        queryText: normalizeString(field(query, 'queryText', 'query_text')),
        queryType: pickEnum(field(query, 'queryType', 'query_type'), queryTypes, 'kql'),
        mitreTactics: normalizeStringArray(field(query, 'mitreTactics', 'mitre_tactics')),
        mitreTechniques: normalizeStringArray(field(query, 'mitreTechniques', 'mitre_techniques')),
        dataSources: normalizeStringArray(field(query, 'dataSources', 'data_sources')),
        tags: normalizeStringArray(field(query, 'tags')),
        falsePositiveRate: pickEnum(field(query, 'falsePositiveRate', 'false_positive_rate'), fpRates, 'medium'),
        createdBy: normalizeString(field(query, 'createdBy', 'created_by')),
        createdAt: normalizeDate(field(query, 'createdAt', 'created_at')),
        lastExecuted: normalizeOptionalDate(field(query, 'lastExecuted', 'last_executed')),
        executionCount: normalizeNumber(field(query, 'executionCount', 'execution_count'))
      }))
    };
  },

  async createThreatHunt(input: {
    huntName: string;
    hypothesis: string;
    description?: string;
    status?: ThreatHunt['status'];
    priority?: ThreatHunt['priority'];
    hunterId?: string;
  }): Promise<ThreatHunt> {
    const envelope = await requestJson('/threat-hunting/hunts', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.hunt ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      huntName: normalizeString(field(row, 'huntName', 'hunt_name')),
      description: normalizeString(field(row, 'description')),
      hypothesis: normalizeString(field(row, 'hypothesis')),
      status: pickEnum(field(row, 'status'), huntStatuses, 'planning'),
      priority: pickEnum(field(row, 'priority'), huntPriorities, 'medium'),
      startedAt: normalizeDate(field(row, 'startedAt', 'started_at')),
      completedAt: normalizeOptionalDate(field(row, 'completedAt', 'completed_at')),
      hunterId: normalizeString(field(row, 'hunterId', 'hunter_id')),
      findingsCount: normalizeNumber(field(row, 'findingsCount', 'findings_count')),
      queriesExecuted: normalizeNumber(field(row, 'queriesExecuted', 'queries_executed'))
    };
  },

  async getReports(): Promise<{ templates: ReportTemplate[]; reports: GeneratedReport[] }> {
    const envelope = await fetchEnvelope('/reports');
    const payload = (envelope.data && typeof envelope.data === 'object' ? envelope.data : {}) as ApiEnvelope;
    const templates = (envelope.templates || payload.templates || []) as ApiRow[];
    const reports = (envelope.reports || payload.reports || []) as ApiRow[];

    return {
      templates: (templates || []).map((template: ApiRow) => ({
        id: normalizeString(field(template, 'id')),
        templateName: normalizeString(field(template, 'templateName', 'template_name')),
        description: normalizeString(field(template, 'description')),
        reportType: pickEnum(field(template, 'reportType', 'report_type'), reportTypes, 'security'),
        templateContent: normalizeJsonObject(field(template, 'templateContent', 'template_content')),
        parameters: normalizeJsonObject(field(template, 'parameters')),
        createdBy: normalizeString(field(template, 'createdBy', 'created_by')),
        createdAt: normalizeDate(field(template, 'createdAt', 'created_at')),
        isPublic: Boolean(field(template, 'isPublic', 'is_public'))
      })),
      reports: (reports || []).map((report: ApiRow) => ({
        id: normalizeString(field(report, 'id')),
        templateId: normalizeString(field(report, 'templateId', 'template_id')),
        reportName: normalizeString(field(report, 'reportName', 'report_name')),
        reportData: normalizeJsonObject(field(report, 'reportData', 'report_data')),
        filePath: normalizeString(field(report, 'filePath', 'file_path')),
        fileFormat: pickEnum(field(report, 'fileFormat', 'file_format'), fileFormats, 'pdf'),
        generatedBy: normalizeString(field(report, 'generatedBy', 'generated_by')),
        generatedAt: normalizeDate(field(report, 'generatedAt', 'generated_at')),
        parametersUsed: normalizeJsonObject(field(report, 'parametersUsed', 'parameters_used'))
      }))
    };
  },

  async createReportTemplate(input: {
    templateName: string;
    description?: string;
    reportType?: ReportTemplate['reportType'];
    isPublic?: boolean;
    templateContent?: JsonValue;
    parameters?: JsonObject;
  }): Promise<ReportTemplate> {
    const envelope = await requestJson('/reports/templates', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(input)
    });

    const payload = envelope.data ?? envelope.template ?? envelope;
    const row = (Array.isArray(payload) ? payload[0] : payload) as ApiRow;

    return {
      id: normalizeString(field(row, 'id')),
      templateName: normalizeString(field(row, 'templateName', 'template_name')),
      description: normalizeString(field(row, 'description')),
      reportType: pickEnum(field(row, 'reportType', 'report_type'), reportTypes, 'security'),
      templateContent: normalizeJsonObject(field(row, 'templateContent', 'template_content')),
      parameters: normalizeJsonObject(field(row, 'parameters')),
      createdBy: normalizeString(field(row, 'createdBy', 'created_by')),
      createdAt: normalizeDate(field(row, 'createdAt', 'created_at')),
      isPublic: Boolean(field(row, 'isPublic', 'is_public'))
    };
  },

  async getLicense(): Promise<License | null> {
    const envelope = await fetchEnvelope('/licensing');
    const row = normalizeJsonObject(envelope.data ?? envelope.license);
    if (!Object.keys(row).length) {
      return null;
    }

    return {
      id: normalizeString(field(row, 'id')),
      licenseKey: normalizeString(field(row, 'licenseKey', 'license_key')),
      licenseType: pickEnum(field(row, 'licenseType', 'license_type'), licenseTypes, 'enterprise'),
      maxUsers: normalizeNumber(field(row, 'maxUsers', 'max_users')),
      maxAgents: normalizeNumber(field(row, 'maxAgents', 'max_agents')),
      usedUsers: normalizeNumber(field(row, 'usedUsers', 'used_users')),
      usedAgents: normalizeNumber(field(row, 'usedAgents', 'used_agents')),
      features: normalizeStringArray(field(row, 'features')),
      issuedTo: normalizeString(field(row, 'issuedTo', 'issued_to')),
      issuedAt: normalizeDate(field(row, 'issuedAt', 'issued_at')),
      expiresAt: normalizeDate(field(row, 'expiresAt', 'expires_at')),
      status: pickEnum(field(row, 'status'), licenseStatuses, 'active')
    };
  },

  async getForensicCases(): Promise<ForensicCase[]> {
    const data = await fetchRows('/forensics', 'cases');

    return data.map((caseRow: ApiRow) => ({
      id: normalizeString(field(caseRow, 'id')),
      caseNumber: normalizeString(field(caseRow, 'caseNumber', 'case_number')),
      title: normalizeString(field(caseRow, 'title')),
      description: normalizeString(field(caseRow, 'description')),
      caseType: pickEnum(field(caseRow, 'caseType', 'case_type'), ['malware', 'data_breach', 'insider_threat', 'fraud', 'other'] as const, 'other'),
      severity: pickEnum(field(caseRow, 'severity'), threatEventSeverities, 'medium'),
      status: pickEnum(field(caseRow, 'status'), ['open', 'investigating', 'analysis', 'closed'] as const, 'open'),
      assignedTo: normalizeString(field(caseRow, 'assignedTo', 'assigned_to')),
      openedAt: normalizeDate(field(caseRow, 'openedAt', 'opened_at')),
      closedAt: normalizeOptionalDate(field(caseRow, 'closedAt', 'closed_at')),
      findings: normalizeString(field(caseRow, 'findings')),
      evidenceCount: normalizeNumber(field(caseRow, 'evidenceCount', 'evidence_count'))
    }));
  }
};
