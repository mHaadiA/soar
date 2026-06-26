export interface ThreatEvent {
  id: string;
  timestamp: Date;
  severity: 'critical' | 'high' | 'medium' | 'low';
  type: string;
  source: string;
  destination: string;
  description: string;
  status: 'active' | 'investigating' | 'resolved';
  indicators: string[];
}

export interface SecurityAlert {
  id: string;
  title: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  status: 'active' | 'investigating' | 'acknowledged' | 'resolved';
  source: string;
  createdAt: Date;
  description: string;
}

export interface CorrelatedAlert {
  id: string;
  type: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  source: string;
  description: string;
  events: string[];
  confidence: number;
  status: 'active' | 'investigating' | 'resolved';
  createdAt: Date;
  updatedAt: Date;
}

export interface Incident {
  id: string;
  incidentNumber: string;
  title: string;
  description: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  status: 'open' | 'investigating' | 'contained' | 'resolved';
  sourceType: 'manual' | 'correlated_alert' | 'threat_event';
  sourceId?: string;
  owner?: string;
  assignedTo?: string;
  tags: string[];
  context: JsonObject;
  createdAt: Date;
  updatedAt: Date;
  closedAt?: Date;
  resolutionSummary?: string;
  dueAt?: Date;
  notes: IncidentNote[];
  statusHistory: IncidentStatusEvent[];
}

export interface IncidentNote {
  id: string;
  body: string;
  author: string;
  createdAt: Date;
}

export interface IncidentStatusEvent {
  id: string;
  status: 'open' | 'investigating' | 'contained' | 'resolved';
  label: string;
  timestamp: Date;
  actor: string;
  note: string;
}

export type JsonPrimitive = string | number | boolean | null;

export type JsonValue = JsonPrimitive | JsonObject | JsonValue[];

export interface JsonObject {
  [key: string]: JsonValue;
}

export interface Asset {
  id: string;
  name: string;
  type: 'server' | 'workstation' | 'network' | 'database' | 'application' | 'cloud' | 'container';
  ip: string;
  status: 'online' | 'offline' | 'compromised' | 'maintenance';
  riskScore: number;
  lastSeen: Date;
  os: string;
  location: string;
  owner: string;
  criticality: 'critical' | 'high' | 'medium' | 'low';
  vulnerabilities: number;
}

export interface AssetVulnerability {
  id: string;
  assetId: string;
  cve?: string;
  title: string;
  severity: 'critical' | 'high' | 'medium' | 'low' | 'informational';
  cvss?: number;
  status: 'open' | 'investigating' | 'mitigated' | 'resolved' | 'accepted' | 'false_positive';
  source: string;
  evidence?: string;
  remediation?: string;
  detectedAt: Date;
  lastSeen: Date;
}

export interface AssetBaselineDeviation {
  id: string;
  assetId: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  anomalyScore: number;
  summary: string;
  status: 'open' | 'resolved';
  detectedAt: Date;
  resolvedAt?: Date;
  details: JsonObject;
}

export interface HoneyPot {
  id: string;
  name: string;
  type: 'web' | 'ssh' | 'database' | 'file' | 'email' | 'iot' | 'scada';
  status: 'active' | 'triggered' | 'inactive';
  interactions: number;
  lastActivity: Date;
  location: { x: number; y: number; z: number };
  attackers: string[];
  techniques: string[];
}

export interface ThreatIntelligence {
  id: string;
  ioc: string;
  type: 'ip' | 'domain' | 'hash' | 'url' | 'email';
  confidence: number;
  severity: 'critical' | 'high' | 'medium' | 'low';
  source: string;
  firstSeen: Date;
  lastSeen: Date;
  tags: string[];
  campaign: string;
  attribution: string;
}

export interface Integration {
  id: string;
  name: string;
  type:
    | 'edr'
    | 'ndr'
    | 'siem'
    | 'syslog'
    | 'firewall'
    | 'waf'
    | 'cloud'
    | 'hci'
    | 'threat_intel'
    | 'sandbox'
    | 'ztna'
    | 'pam'
    | 'deception'
    | 'sdn'
    | 'identity'
    | 'case_management'
    | 'xdr'
    | 'mail_security'
    | 'proxy';
  vendor: 'sangfor' | 'fortinet' | 'qradar' | 'splunk' | 'cisco' | 'huawei' | 'microsoft' | 'aws' | 'azure' | 'gcp' | 'custom';
  status: 'connected' | 'disconnected' | 'error';
  lastSync: Date;
  eventsReceived: number;
  healthScore: number;
  pollInterval?: number;
  config?: JsonObject;
}

export interface CloudResource {
  id: string;
  name: string;
  type: 'ec2' | 'rds' | 's3' | 'lambda' | 'ecs' | 'eks' | 'storage' | 'network';
  provider: 'aws' | 'azure' | 'gcp' | 'sangfor';
  region: string;
  status: 'running' | 'stopped' | 'terminated' | 'error';
  securityScore: number;
  compliance: JsonValue[];
  tags: string[];
}

export interface ZeroTrustPolicy {
  id: string;
  name: string;
  description?: string;
  policyType: 'device' | 'user' | 'network' | 'application' | 'data';
  conditions: JsonObject;
  actions: JsonObject;
  trustScoreThreshold: number;
  enabled: boolean;
  createdAt: Date;
}

export interface ZeroTrustDevice {
  id: string;
  deviceId: string;
  userId: string;
  deviceName?: string;
  deviceType: 'laptop' | 'desktop' | 'mobile' | 'tablet' | 'server';
  os?: string;
  trustScore: number;
  lastVerification?: Date;
  registeredAt: Date;
  status: 'active' | 'suspended' | 'revoked';
}

export interface ExecutiveMetric {
  id: string;
  metricName: string;
  metricType: 'security' | 'compliance' | 'operational' | 'financial';
  value: number;
  targetValue?: number;
  unit?: string;
  trend?: 'up' | 'down' | 'stable';
  periodStart: Date;
  periodEnd: Date;
}

export interface ForensicCase {
  id: string;
  caseNumber: string;
  title: string;
  description?: string;
  caseType: 'malware' | 'data_breach' | 'insider_threat' | 'fraud' | 'other';
  severity: 'critical' | 'high' | 'medium' | 'low';
  status: 'open' | 'investigating' | 'analysis' | 'closed';
  assignedTo?: string;
  openedAt: Date;
  closedAt?: Date;
  findings?: string;
  evidenceCount: number;
}

export interface ForensicEvidence {
  id: string;
  caseId: string;
  evidenceNumber: string;
  evidenceType: 'disk_image' | 'memory_dump' | 'network_capture' | 'log_file' | 'file' | 'screenshot' | 'other';
  description?: string;
  fileHash?: string;
  fileSize?: number;
  storageLocation?: string;
  collectedBy?: string;
  collectedAt: Date;
  chainOfCustody: JsonObject[];
  metadata: JsonObject;
}

export interface ThreatHunt {
  id: string;
  huntName: string;
  description?: string;
  hypothesis: string;
  status: 'planning' | 'active' | 'completed' | 'cancelled';
  priority: 'critical' | 'high' | 'medium' | 'low';
  startedAt: Date;
  completedAt?: Date;
  hunterId?: string;
  findingsCount: number;
  queriesExecuted: number;
}

export interface HuntingQuery {
  id: string;
  queryName: string;
  description?: string;
  queryText: string;
  queryType: 'kql' | 'spl' | 'sql' | 'sigma' | 'yara';
  mitreTactics: string[];
  mitreTechniques: string[];
  dataSources: string[];
  tags: string[];
  falsePositiveRate?: 'low' | 'medium' | 'high';
  createdBy?: string;
  createdAt: Date;
  lastExecuted?: Date;
  executionCount: number;
}

export interface HuntingFinding {
  id: string;
  huntId: string;
  queryId?: string;
  findingTitle: string;
  description?: string;
  severity: 'critical' | 'high' | 'medium' | 'low' | 'informational';
  affectedAssets: JsonValue[];
  indicators: JsonValue[];
  recommendedActions?: string;
  status: 'new' | 'investigating' | 'confirmed' | 'false_positive' | 'resolved';
  discoveredAt: Date;
  resolvedAt?: Date;
}

export interface ComplianceFramework {
  id: string;
  frameworkName: string;
  frameworkCode: string;
  version?: string;
  description?: string;
  authority?: string;
  category?: 'regulatory' | 'industry' | 'internal';
  enabled: boolean;
  controlsCount: number;
  lastAssessment?: Date;
}

export interface ComplianceControl {
  id: string;
  frameworkId: string;
  controlId: string;
  controlName: string;
  description?: string;
  category?: string;
  verificationType?: 'asset_inventory' | 'vulnerability_management' | 'integration_health' | 'syslog_ingestion' | 'incident_response' | 'manual';
  implementationGuidance?: string;
  testingProcedures?: string;
  required: boolean;
  automated: boolean;
  enabled?: boolean;
}

export interface ComplianceAssessment {
  id: string;
  frameworkId: string;
  controlId: string;
  assessmentDate: Date;
  assessorId?: string;
  status: 'compliant' | 'non_compliant' | 'partial' | 'not_applicable';
  score?: number;
  findings?: string;
  remediationPlan?: string;
  nextAssessmentDate?: Date;
}

export interface ComplianceEvidence {
  id: string;
  frameworkId: string;
  controlId: string;
  sourceType: string;
  sourceId?: string;
  result: 'pass' | 'fail' | 'partial' | 'not_applicable';
  summary: string;
  details: JsonObject;
  collectedAt: Date;
}

export interface User {
  id: string;
  email: string;
  fullName?: string;
  department?: string;
  title?: string;
  phone?: string;
  status: 'active' | 'inactive' | 'locked';
  lastLogin?: Date;
  createdAt: Date;
  updatedAt: Date;
}

export interface Role {
  id: string;
  roleName: string;
  description?: string;
  isSystemRole: boolean;
  createdAt: Date;
}

export interface Permission {
  id: string;
  permissionName: string;
  description?: string;
  resource: string;
  action: 'create' | 'read' | 'update' | 'delete' | 'execute';
  createdAt: Date;
}

export interface License {
  id: string;
  licenseKey: string;
  licenseType: 'enterprise' | 'professional' | 'standard' | 'trial';
  maxUsers?: number;
  maxAgents?: number;
  usedUsers?: number;
  usedAgents?: number;
  features: string[];
  issuedTo: string;
  issuedAt: Date;
  expiresAt: Date;
  status: 'active' | 'expired' | 'suspended' | 'revoked';
}

export interface AuthUser {
  id: string;
  email: string;
  role: string;
  name: string;
  department?: string;
  title?: string;
}

export interface ReportTemplate {
  id: string;
  templateName: string;
  description?: string;
  reportType: 'security' | 'compliance' | 'operational' | 'executive' | 'custom';
  templateContent: JsonValue;
  parameters: JsonObject;
  createdBy?: string;
  createdAt: Date;
  isPublic: boolean;
}

export interface GeneratedReport {
  id: string;
  templateId?: string;
  reportName: string;
  reportData: JsonValue;
  filePath?: string;
  fileFormat?: 'pdf' | 'html' | 'json' | 'csv' | 'xlsx';
  generatedBy?: string;
  generatedAt: Date;
  parametersUsed: JsonObject;
}

export interface SystemSettings {
  id: string;
  settingKey: string;
  settingValue: JsonValue;
  settingType: 'string' | 'number' | 'boolean' | 'json' | 'array';
  category: string;
  description?: string;
  isSensitive: boolean;
  updatedBy?: string;
  updatedAt: Date;
}

export interface WazuhAgent {
  id: string;
  agentId: string;
  agentName: string;
  ipAddress?: string;
  osPlatform?: string;
  osVersion?: string;
  status: 'active' | 'disconnected' | 'never_connected' | 'pending';
  lastKeepAlive?: Date;
  registrationDate: Date;
  agentGroups: string[];
  version?: string;
}

export interface WazuhAlert {
  id: string;
  alertId: string;
  agentId?: string;
  ruleId: number;
  ruleDescription?: string;
  ruleLevel: number;
  timestamp: Date;
  location?: string;
  fullLog?: string;
  decoderName?: string;
  mitreTactic: string[];
  mitreTechnique: string[];
  data: JsonObject;
}

export interface MispEvent {
  id: string;
  eventId: string;
  eventInfo: string;
  threatLevel?: 'high' | 'medium' | 'low' | 'undefined';
  analysis?: 'initial' | 'ongoing' | 'complete';
  distribution?: number;
  published: boolean;
  attributes: JsonValue[];
  tags: string[];
  galaxyClusters: JsonValue[];
  createdAt: Date;
  updatedAt: Date;
  syncedAt: Date;
}

export interface TheHiveCase {
  id: string;
  caseId: string;
  caseNumber?: number;
  title: string;
  description?: string;
  severity?: number;
  tlp?: number;
  pap?: number;
  status: 'Open' | 'Resolved' | 'Deleted';
  assignedTo?: string;
  tags: string[];
  observables: JsonValue[];
  tasks: JsonValue[];
  createdAt: Date;
  updatedAt: Date;
  syncedAt: Date;
}

export type ModuleId =
  | 'mission-control'
  | 'command-dashboard'
  | 'soc-performance'
  | 'alerts'
  | 'alert-lifecycle'
  | 'incidents'
  | 'investigation-workspace'
  | 'log-sources'
  | 'integrations'
  | 'parser-quality'
  | 'data-quality'
  | 'network-topology'
  | 'geographic-threat-map'
  | 'threat-heat-map'
  | 'detection-qa'
  | 'mitre-coverage'
  | 'threat-hunting'
  | 'attack-patterns'
  | 'anomaly-analytics'
  | 'wazuh-endpoint-visibility'
  | 'identity-ad-monitoring'
  | 'asset-management'
  | 'user-risk-profile'
  | 'soar'
  | 'playbooks'
  | 'response-queue'
  | 'containment-exports'
  | 'vulnerability-exposure'
  | 'security-posture'
  | 'threat-intelligence'
  | 'compliance-center'
  | 'audit-evidence'
  | 'executive-management-pack'
  | 'management-signoffs'
  | 'backup-restore-dr'
  | 'performance-retention-capacity'
  | 'reports'
  | 'users-rbac'
  | 'settings'
  | 'digital-twin'
  | 'global-attack-map'
  | 'dashboard'
  | 'executive'
  | 'zero-trust'
  | 'threat-intel'
  | 'forensics'
  | 'assets'
  | 'honeypots'
  | 'compliance'
  | 'cloud'
  | 'users'
  | 'licensing';

export interface DataFreshness {
  lastEventSeen?: string | null;
  eventFreshnessMinutes?: number | null;
  [key: string]: JsonValue | undefined;
}

export interface SocFreshness {
  status: 'live' | 'fresh' | 'stale' | 'empty' | 'missing' | 'not_configured' | 'partial' | 'error';
  warnings: string[];
}

export interface SocEnvelope<T = JsonValue> {
  success: boolean;
  generatedAt: string;
  freshness: SocFreshness;
  dataFreshness: DataFreshness;
  sourceViews: string[];
  warnings: string[];
  data: T;
}

export type ShellDrawerKind = 'approval' | 'packet' | 'response' | 'command';

export type AnalystRoleView = 'L1' | 'L2' | 'Manager';

export interface ShellStatusSummary {
  criticalAlerts: number;
  activeThreats: number;
  sourceWarnings: number;
  systemHealth: 'healthy' | 'degraded' | 'not_configured';
  dataFreshnessLabel: string;
  latencyMs: number;
  pollingMode: string;
}

export interface ShellAction {
  kind: ShellDrawerKind;
  title: string;
  summary: string;
  detail?: string;
  module?: ModuleId;
  context?: JsonObject;
}

export interface ShellProps {
  activeModule?: ModuleId;
  onNavigate?: (module: ModuleId) => void;
  onOpenDrawer?: (action: ShellAction) => void;
  onRefresh?: () => void;
  onSetAutonomyMode?: (mode: 'observe' | 'assist' | 'containment') => void;
  globalSearch?: string;
  onGlobalSearchChange?: (query: string) => void;
  roleView?: AnalystRoleView;
  onRoleViewChange?: (role: AnalystRoleView) => void;
  shellStatus?: ShellStatusSummary;
  currentUser?: AuthUser | null;
  onSignOut?: () => void;
}
