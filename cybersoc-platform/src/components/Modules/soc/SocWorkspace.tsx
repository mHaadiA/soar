import { useEffect, useMemo, useState } from 'react';
import { api } from '../../../services/api';
import type { ModuleId, ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import EmptyState from '../../Soc/EmptyState';
import ErrorState from '../../Soc/ErrorState';
import EvidenceLink from '../../Soc/EvidenceLink';
import GrafanaDrilldownButton from '../../Soc/GrafanaDrilldownButton';
import KpiCard from '../../Soc/KpiCard';
import PriorityQueueTable from '../../Soc/PriorityQueueTable';
import SourceProvenance from '../../Soc/SourceProvenance';
import StatusPill from '../../Soc/StatusPill';
import WorkspaceShell from '../../Soc/WorkspaceShell';
import DigitalTwin from './DigitalTwin';
import WazuhConsole from './WazuhConsole';

interface SocWorkspaceProps extends ShellProps {
  title: string;
  subtitle: string;
  endpoint:
    | 'summary'
    | 'command-dashboard'
    | 'soc-performance'
    | 'priority-queues'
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
    | 'user-risk-profile'
    | 'soar'
    | 'playbooks'
    | 'response-queue'
    | 'containment-exports'
    | 'vulnerability-exposure'
    | 'security-posture'
    | 'threat-intelligence'
    | 'governance'
    | 'compliance'
    | 'audit-evidence'
    | 'executive-management-pack'
    | 'management-signoffs'
    | 'backup-restore-dr'
    | 'performance-retention-capacity'
    | 'reports'
    | 'users-roles'
    | 'system-health';
  grafanaHint?: string;
}

interface WorkspaceConfig {
  kpis: Array<{ key: string; label: string; detail?: string }>;
  queues: Array<{ key: string; title: string; columns?: string[]; emptyMessage?: string }>;
  emptyState: { title: string; detail: string };
}

function isPlainRecord(value: unknown): value is Record<string, unknown> {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

function findPrimaryObject(data: Record<string, unknown>) {
  const candidates = ['kpi', 'kpis', 'summary', 'score', 'performance', 'posture', 'latestDrill', 'latest', 'manager', 'services'];
  for (const key of candidates) {
    if (isPlainRecord(data[key])) {
      return data[key] as Record<string, unknown>;
    }
  }

  return data;
}

function hasStructuredContent(data: Record<string, unknown>) {
  return Object.values(data).some((value) => {
    if (Array.isArray(value)) {
      return value.length > 0;
    }

    if (isPlainRecord(value)) {
      return Object.keys(value).length > 0;
    }

    return value != null && value !== '';
  });
}

const workspaceConfig: Record<SocWorkspaceProps['endpoint'], WorkspaceConfig> = {
  summary: {
    kpis: [
      { key: 'activeThreats', label: 'Active Threats' },
      { key: 'criticalHighAlerts', label: 'Critical/High Alerts' },
      { key: 'openIncidents', label: 'Open Incidents' },
      { key: 'dataQualityScore', label: 'Data Quality' },
      { key: 'detectionQaScore', label: 'Detection QA' },
      { key: 'compliancePercent', label: 'Compliance' },
      { key: 'drResilienceScore', label: 'Resilience' },
      { key: 'performanceScore', label: 'Performance' }
    ],
    queues: [{ key: 'missionStatus', title: 'Mission Status Strip', columns: ['key', 'state'] }],
    emptyState: { title: 'No mission status', detail: 'Mission summary unavailable or views missing.' }
  },
  'command-dashboard': {
    kpis: [
      { key: 'events_24h', label: 'Events 24h' },
      { key: 'active_alerts', label: 'Active Alerts' },
      { key: 'open_incidents', label: 'Open Incidents' },
      { key: 'connected_sources', label: 'Connected Sources' }
    ],
    queues: [
      { key: 'criticalAlerts', title: 'Critical Alert Feed' },
      { key: 'topSources', title: 'Top Event Sources', columns: ['source', 'count'] }
    ],
    emptyState: { title: 'Dashboard unavailable', detail: 'Command dashboard data not returned from backend.' }
  },
  'soc-performance': {
    kpis: [
      { key: 'alerts_24h', label: 'Alerts 24h' },
      { key: 'critical_alerts_24h', label: 'Critical Alerts' },
      { key: 'high_alerts_24h', label: 'High Alerts' },
      { key: 'open_incidents', label: 'Open Incidents' },
      { key: 'mttd_minutes', label: 'MTTD', detail: 'Requires workflow timestamps from real alert detection records.' },
      { key: 'mtta_minutes', label: 'MTTA', detail: 'Requires analyst acknowledgement timestamps.' },
      { key: 'mttr_minutes', label: 'MTTR', detail: 'Requires linked incident closure timestamps.' },
      { key: 'sla_attainment_pct', label: 'SLA %', detail: 'Requires complete MTTD, MTTA, and MTTR workflow evidence.' },
      { key: 'wazuh_agents_total', label: 'Wazuh Agents' },
      { key: 'wazuh_agents_active', label: 'Active Agents' },
      { key: 'wazuh_sca_failed', label: 'SCA Failures' },
      { key: 'wazuh_vulnerabilities', label: 'Vulnerabilities' }
    ],
    queues: [{ key: 'performanceTrend', title: 'Alert Volume Trend', emptyMessage: 'No live alert trend buckets were returned for the current window.' }],
    emptyState: { title: 'Awaiting live SOC performance data', detail: 'Connect Wazuh alerts, incident workflow timestamps, and optional Prometheus/Grafana sources to populate all KPIs.' }
  },
  'priority-queues': {
    kpis: [],
    queues: [
      { key: 'alerts', title: 'Critical/High Alert Queue' },
      { key: 'incidents', title: 'Incident/SLA Queue' }
    ],
    emptyState: { title: 'No live events', detail: 'No SOC queue data is currently available.' }
  },
  'log-sources': {
    kpis: [],
    queues: [
      { key: 'register', title: 'Log Source Register' },
      { key: 'health', title: 'Ingestion Health' }
    ],
    emptyState: { title: 'No source telemetry', detail: 'Log source telemetry views are missing or empty.' }
  },
  integrations: {
    kpis: [],
    queues: [{ key: 'integrations', title: 'Connected Integrations' }],
    emptyState: { title: 'No integrations', detail: 'No third-party integrations configured.' }
  },
  'parser-quality': {
    kpis: [],
    queues: [
      { key: 'bySource', title: 'Quality by Source' },
      { key: 'hardeningQueue', title: 'Parser Hardening Queue' }
    ],
    emptyState: { title: 'Parser quality unavailable', detail: 'Parser quality views not connected.' }
  },
  'data-quality': {
    kpis: [],
    queues: [{ key: 'byParser', title: 'Data Quality by Parser' }],
    emptyState: { title: 'Data quality unavailable', detail: 'Data quality metrics missing.' }
  },
  'network-topology': {
    kpis: [],
    queues: [{ key: 'topology', title: 'Network Topology Inventory' }],
    emptyState: { title: 'Topology unavailable', detail: 'Network topology map data not configured.' }
  },
  'geographic-threat-map': {
    kpis: [],
    queues: [{ key: 'locations', title: 'Threat Origins' }],
    emptyState: { title: 'Map unavailable', detail: 'Geographic threat data missing.' }
  },
  'threat-heat-map': {
    kpis: [],
    queues: [{ key: 'heat', title: 'Threat Density' }],
    emptyState: { title: 'Heat map unavailable', detail: 'Threat density data missing.' }
  },
  'detection-qa': {
    kpis: [],
    queues: [
      { key: 'tests', title: 'Detection QA Tests' },
      { key: 'findings', title: 'Detection QA Findings' }
    ],
    emptyState: { title: 'Detection QA data missing', detail: 'No QA test result views available.' }
  },
  'mitre-coverage': {
    kpis: [],
    queues: [{ key: 'mitre', title: 'MITRE ATT&CK Matrix Coverage' }],
    emptyState: { title: 'Coverage data missing', detail: 'MITRE mapping views not available.' }
  },
  'threat-hunting': {
    kpis: [],
    queues: [
      { key: 'hunts', title: 'Active Threat Hunts' },
      { key: 'queries', title: 'Saved Hunting Queries' }
    ],
    emptyState: { title: 'Threat intel unavailable', detail: 'No IOC or TI source data returned.' }
  },
  'attack-patterns': {
    kpis: [],
    queues: [{ key: 'patterns', title: 'Identified Attack Patterns' }],
    emptyState: { title: 'No patterns identified', detail: 'Attack chain analysis views missing.' }
  },
  'anomaly-analytics': {
    kpis: [],
    queues: [{ key: 'anomalies', title: 'Detected Anomalies' }],
    emptyState: { title: 'No anomalies', detail: 'Statistical or ML anomaly data unavailable.' }
  },
  'wazuh-endpoint-visibility': {
    kpis: [
      { key: 'total_agents', label: 'Total Agents' },
      { key: 'active_agents', label: 'Active Agents' },
      { key: 'disconnected_agents', label: 'Disconnected' }
    ],
    queues: [
      { key: 'endpoints', title: 'Endpoint Inventory' },
      { key: 'latestAlerts', title: 'Latest Wazuh Alerts' }
    ],
    emptyState: { title: 'No Wazuh agents', detail: 'Wazuh telemetry not integrated or no agent data present.' }
  },
  'identity-ad-monitoring': {
    kpis: [],
    queues: [{ key: 'failedLogons', title: 'Suspicious Identity Events' }],
    emptyState: { title: 'No identity events', detail: 'AD/Identity monitoring not configured.' }
  },
  'user-risk-profile': {
    kpis: [],
    queues: [{ key: 'profiles', title: 'User Risk Scores' }],
    emptyState: { title: 'No risk profiles', detail: 'User behavior analytics not available.' }
  },
  soar: {
    kpis: [],
    queues: [
      { key: 'recommendationQueue', title: 'SOAR Pending Review' },
      { key: 'executionQueue', title: 'SOAR Execution Queue' }
    ],
    emptyState: { title: 'SOAR queue empty', detail: 'No pending recommendations or execution events.' }
  },
  playbooks: {
    kpis: [],
    queues: [{ key: 'playbooks', title: 'Automation Playbooks' }],
    emptyState: { title: 'No playbooks', detail: 'SOAR playbooks not configured.' }
  },
  'response-queue': {
    kpis: [],
    queues: [{ key: 'actions', title: 'Pending Response Actions' }],
    emptyState: { title: 'Queue empty', detail: 'No pending response or containment actions.' }
  },
  'containment-exports': {
    kpis: [],
    queues: [{ key: 'exportHistory', title: 'Containment Export History' }],
    emptyState: { title: 'No exports', detail: 'No blocklist or isolation exports found.' }
  },
  'vulnerability-exposure': {
    kpis: [],
    queues: [
      { key: 'criticalQueue', title: 'Critical Vulnerability Queue' },
      { key: 'remediationQueue', title: 'Remediation Tasks' }
    ],
    emptyState: { title: 'Scanner feed not connected', detail: 'Vulnerability queues unavailable or empty.' }
  },
  'security-posture': {
    kpis: [],
    queues: [{ key: 'posture', title: 'Domain Posture Scores' }],
    emptyState: { title: 'Posture unknown', detail: 'Security posture assessment views missing.' }
  },
  'threat-intelligence': {
    kpis: [],
    queues: [
      { key: 'iocInventory', title: 'IOC Inventory' },
      { key: 'iocMatches', title: 'IOC Matches' }
    ],
    emptyState: { title: 'Threat intel unavailable', detail: 'No IOC or TI source data returned.' }
  },
  governance: {
    kpis: [],
    queues: [{ key: 'cadence', title: 'Governance Cadence' }],
    emptyState: { title: 'Governance data missing', detail: 'Governance cadence views unavailable.' }
  },
  compliance: {
    kpis: [],
    queues: [
      { key: 'controls', title: 'Compliance Control Detail' },
      { key: 'gaps', title: 'Open Compliance Gaps' }
    ],
    emptyState: { title: 'Compliance implementation unknown', detail: 'Compliance views missing or stale.' }
  },
  'audit-evidence': {
    kpis: [],
    queues: [{ key: 'evidenceRuns', title: 'Audit Evidence Packages' }],
    emptyState: { title: 'No evidence collected', detail: 'Compliance evidence collector not run.' }
  },
  'executive-management-pack': {
    kpis: [],
    queues: [
      { key: 'scorecard', title: 'Executive Scorecard' },
      { key: 'decisions', title: 'Management Decisions' }
    ],
    emptyState: { title: 'Executive pack unavailable', detail: 'No executive scorecard or report register rows found.' }
  },
  'management-signoffs': {
    kpis: [],
    queues: [{ key: 'signoffs', title: 'Required Management Signoffs' }],
    emptyState: { title: 'No signoffs required', detail: 'No pending governance approvals.' }
  },
  'backup-restore-dr': {
    kpis: [],
    queues: [
      { key: 'backupLatest', title: 'Latest Backup Evidence' },
      { key: 'drillHistory', title: 'Restore Drill History' }
    ],
    emptyState: { title: 'DR evidence unavailable', detail: 'Backup/restore drill data not present.' }
  },
  'performance-retention-capacity': {
    kpis: [],
    queues: [
      { key: 'apiLatency', title: 'API Latency' },
      { key: 'dbHealth', title: 'DB Table Health' }
    ],
    emptyState: { title: 'Performance metrics unavailable', detail: 'No performance and capacity views available.' }
  },
  reports: {
    kpis: [],
    queues: [],
    emptyState: { title: 'No reports available', detail: 'No report evidence files were discovered.' }
  },
  'users-roles': {
    kpis: [],
    queues: [
      { key: 'users', title: 'SOC Users' },
      { key: 'roles', title: 'RBAC Roles' }
    ],
    emptyState: { title: 'No users', detail: 'User management views unavailable.' }
  },
  'system-health': {
    kpis: [],
    queues: [{ key: 'services', title: 'Platform Service Status' }],
    emptyState: { title: 'Health status unavailable', detail: 'System health check failed.' }
  }
};

const endpointMap = {
  'wazuh-dashboard': WazuhConsole,
  'wazuh-analyst-console': WazuhConsole,
  'wazuh-console': WazuhConsole,
  wazuh_console: WazuhConsole,
  'digital-twin': DigitalTwin,
  digital_twin: DigitalTwin,
  summary: () => api.getSocMissionSummary(),
  'command-dashboard': () => api.getSocCommandDashboard(),
  'soc-performance': () => api.getSocPerformance(),
  'priority-queues': () => api.getSocPriorityQueues(),
  'log-sources': () => api.getSocLogSources(),
  integrations: () => api.getSocIntegrations(),
  'parser-quality': () => api.getSocParserQuality(),
  'data-quality': () => api.getSocDataQuality(),
  'network-topology': () => api.getSocNetworkTopology(),
  'geographic-threat-map': () => api.getSocGeographicThreatMap(),
  'threat-heat-map': () => api.getSocThreatHeatMap(),
  'detection-qa': () => api.getSocDetectionQa(),
  'mitre-coverage': () => api.getSocMitreCoverage(),
  'threat-hunting': () => api.getSocThreatHunting(),
  'attack-patterns': () => api.getSocAttackPatterns(),
  'anomaly-analytics': () => api.getSocAnomalyAnalytics(),
  'wazuh-endpoint-visibility': () => api.getSocWazuhStatus(),
  'identity-ad-monitoring': () => api.getSocIdentityAdMonitoring(),
  'user-risk-profile': () => api.getSocUserRiskProfile(),
  soar: () => api.getSocSoar(),
  playbooks: () => api.getSocPlaybooks(),
  'response-queue': () => api.getSocResponseQueue(),
  'containment-exports': () => api.getSocContainmentExports(),
  'vulnerability-exposure': () => api.getSocVulnerabilityExposure(),
  'security-posture': () => api.getSocSecurityPosture(),
  'threat-intelligence': () => api.getSocThreatIntelligence(),
  governance: () => api.getSocGovernance(),
  compliance: () => api.getSocCompliance(),
  'audit-evidence': () => api.getSocAuditEvidence(),
  'executive-management-pack': () => api.getSocExecutiveManagementPack(),
  'management-signoffs': () => api.getSocManagementSignoffs(),
  'backup-restore-dr': () => api.getSocBackupRestoreDr(),
  'performance-retention-capacity': () => api.getSocPerformanceRetentionCapacity(),
  reports: () => api.getSocReports(),
  'users-roles': () => api.getSocUsersRbac(),
  'system-health': () => api.getSocSystemHealth()
} as const;

export default function SocWorkspace({ title, subtitle, endpoint, grafanaHint, onNavigate, onOpenDrawer }: SocWorkspaceProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let active = true;
    setLoading(true);
    endpointMap[endpoint]()
      .then((response) => {
        if (active) {
          setPayload(response as SocEnvelope<Record<string, unknown>>);
          setError('');
        }
      })
      .catch((err) => {
        if (active) {
          setError(err instanceof Error ? err.message : 'Unknown error');
          setPayload(null);
        }
      })
      .finally(() => {
        if (active) {
          setLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [endpoint]);

  const config = workspaceConfig[endpoint];
  const moduleByEndpoint: Partial<Record<SocWorkspaceProps['endpoint'], ModuleId>> = {
    summary: 'mission-control',
    'command-dashboard': 'command-dashboard',
    'soc-performance': 'soc-performance',
    'priority-queues': 'alerts',
    'log-sources': 'log-sources',
    integrations: 'integrations',
    'parser-quality': 'parser-quality',
    'data-quality': 'data-quality',
    'network-topology': 'network-topology',
    'geographic-threat-map': 'geographic-threat-map',
    'threat-heat-map': 'threat-heat-map',
    'detection-qa': 'detection-qa',
    'mitre-coverage': 'mitre-coverage',
    'threat-hunting': 'threat-hunting',
    'attack-patterns': 'attack-patterns',
    'anomaly-analytics': 'anomaly-analytics',
    'wazuh-endpoint-visibility': 'wazuh-endpoint-visibility',
    'identity-ad-monitoring': 'identity-ad-monitoring',
    'user-risk-profile': 'user-risk-profile',
    soar: 'soar',
    playbooks: 'playbooks',
    'response-queue': 'response-queue',
    'containment-exports': 'containment-exports',
    'vulnerability-exposure': 'vulnerability-exposure',
    'security-posture': 'security-posture',
    'threat-intelligence': 'threat-intelligence',
    governance: 'compliance-center',
    compliance: 'compliance-center',
    'audit-evidence': 'audit-evidence',
    'executive-management-pack': 'executive-management-pack',
    'management-signoffs': 'management-signoffs',
    'backup-restore-dr': 'backup-restore-dr',
    'performance-retention-capacity': 'performance-retention-capacity',
    reports: 'reports',
    'users-roles': 'users-rbac',
    'system-health': 'settings'
  };
  const kpiTargetMap: Partial<Record<SocWorkspaceProps['endpoint'], Partial<Record<string, ModuleId>>>> = {
    summary: {
      'Active Threats': 'alerts',
      'Critical/High Alerts': 'alert-lifecycle',
      'Open Incidents': 'incidents',
      'Data Quality': 'data-quality',
      'Detection QA': 'detection-qa',
      Compliance: 'compliance-center',
      Resilience: 'backup-restore-dr',
      Performance: 'performance-retention-capacity'
    }
  };

  const kpis = useMemo<Array<{ label: string; value: string | number; detail?: string }>>(() => {
    if (!payload?.data) {
      return [] as Array<{ label: string; value: string | number }>;
    }
    const data = payload.data as Record<string, unknown>;
    const source = findPrimaryObject(data);
    const autoKpis = Object.entries(source)
        .filter(([, value]) => ['string', 'number', 'boolean'].includes(typeof value))
        .slice(0, 6)
        .map(([label, value]) => ({ label, value: typeof value === 'boolean' ? (value ? 'true' : 'false') : String(value) }));
    if (!config.kpis.length) {
      return autoKpis;
    }

    const configuredKpis = config.kpis.map((item) => {
      const value = source[item.key];
      return {
        label: item.label,
        value: value == null ? 'Awaiting live data' : String(value),
        detail: value == null ? item.detail || 'Metric is unavailable from current live sources.' : item.detail
      };
    });

    const configuredMatches = configuredKpis.filter((item) => item.value !== 'Awaiting live data');
    if (configuredMatches.length) {
      return configuredKpis;
    }

    return autoKpis;
  }, [payload, config.kpis]);

  const queues = useMemo<Array<{ key: string; title: string; rows: Array<Record<string, unknown>>; columns?: string[]; emptyMessage?: string }>>(() => {
    const data = (payload?.data || {}) as Record<string, unknown>;
    const primary = findPrimaryObject(data);
    if (config.queues.length) {
      return config.queues.map((queue) => ({
        key: queue.key,
        title: queue.title,
        rows: (Array.isArray(data[queue.key]) ? data[queue.key] : Array.isArray(primary[queue.key]) ? primary[queue.key] : []) as Array<Record<string, unknown>>,
        columns: queue.columns,
        emptyMessage: queue.emptyMessage
      })).filter((queue) => queue.rows.length || !hasStructuredContent(data));
    }
    return Object.entries(data)
      .filter(([, value]) => Array.isArray(value))
      .map(([key, value]) => ({ key, title: key, rows: value as Array<Record<string, unknown>> }));
  }, [payload, config.queues]);

  return (
    <WorkspaceShell title={title} subtitle={subtitle}>
      {loading ? <EmptyState title="Loading workspace" detail="Fetching operational data from backend views." /> : null}
      {!loading && error ? <ErrorState message={error} /> : null}
      {!loading && !error && payload ? (
        <>
          <div className="flex flex-wrap items-center gap-3">
            <DataFreshnessBadge
              generatedAt={payload.generatedAt}
              freshnessMinutes={typeof payload.dataFreshness?.eventFreshnessMinutes === 'number' ? payload.dataFreshness.eventFreshnessMinutes : null}
            />
            <StatusPill state={payload.freshness.status === 'live' || payload.freshness.status === 'fresh' ? 'healthy' : payload.freshness.status === 'empty' ? 'watch' : 'attention'} />
            <span className="text-xs text-slate-400">
              {payload.freshness.warnings.length ? 'Some sources missing or stale' : `Freshness: ${payload.freshness.status}`}
            </span>
          </div>

          {grafanaHint ? <GrafanaDrilldownButton href={`/grafana`} label={grafanaHint} /> : null}

          <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
            {kpis.length ? kpis.map((kpi) => (
              <KpiCard
                key={kpi.label}
                label={kpi.label}
                value={kpi.value}
                detail={kpi.detail}
                onClick={() => {
                  const target = kpiTargetMap[endpoint]?.[kpi.label];
                  if (target) {
                    onNavigate?.(target);
                    return;
                  }

                  onOpenDrawer?.({
                    kind: 'packet',
                    title: `${title} KPI`,
                    summary: kpi.label,
                    detail: String(kpi.value),
                    module: moduleByEndpoint[endpoint],
                    context: {
                      label: kpi.label,
                      value: String(kpi.value),
                      source_views: payload.sourceViews
                    }
                  });
                }}
              />
            )) : <KpiCard label="Status" value="Awaiting live KPI data" detail="Endpoint returned no KPI fields. Check the source provenance panel and /api/soc/performance." />}
          </div>

          <div className="grid gap-5 xl:grid-cols-[1.5fr_1fr]">
            <div className="space-y-5">
              {queues.length ? (
                queues.slice(0, 3).map((queue) => (
                  <PriorityQueueTable
                    key={queue.key}
                    title={queue.title}
                    rows={queue.rows}
                    columns={queue.columns}
                    emptyMessage={queue.emptyMessage}
                    onRowClick={(row) =>
                      onOpenDrawer?.({
                        kind: 'packet',
                        title: queue.title,
                        summary: `${title} row detail.`,
                        detail: Object.entries(row).slice(0, 3).map(([key, value]) => `${key}: ${String(value ?? '')}`).join(' • '),
                        module: moduleByEndpoint[endpoint],
                        context: row as never
                      })
                    }
                  />
                ))
              ) : (
                <EmptyState title={config.emptyState.title} detail={payload?.freshness.status === 'empty' ? config.emptyState.detail : 'No list-based sections were returned, but the endpoint is still responding.'} />
              )}

              {Array.isArray((payload.data as Record<string, unknown>).reports) ? (
                <div className="rounded-3xl border border-white/10 bg-slate-950/50 p-5">
                  <h3 className="mb-3 text-lg font-semibold text-white">Reports and Evidence</h3>
                  <div className="space-y-2">
                    {((payload.data as Record<string, unknown>).reports as Array<Record<string, unknown>>)
                      .slice(0, 20)
                      .map((item) => (
                        <EvidenceLink
                          key={String(item.relativePath || item.name || Math.random())}
                          path={String(item.relativePath || item.name || 'unknown')}
                          modifiedAt={typeof item.modifiedAt === 'string' ? item.modifiedAt : undefined}
                        />
                      ))}
                  </div>
                </div>
              ) : null}
            </div>
            <SourceProvenance sourceViews={payload.sourceViews} warnings={payload.freshness.warnings.length ? payload.freshness.warnings : payload.warnings} />
          </div>
        </>
      ) : null}
    </WorkspaceShell>
  );
}
