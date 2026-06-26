import { lazy, Suspense, useEffect, useState } from 'react';
import SignInScreen from './components/Auth/SignInScreen';
import { api } from './services/api';
import { applyTheme, getStoredTheme } from './lib/theme-manager';
import type { AnalystRoleView, AuthUser, ModuleId, ShellAction, ShellProps, ShellStatusSummary } from './types';
const Sidebar = lazy(() => import('./components/Layout/Sidebar'));
const Header = lazy(() => import('./components/Layout/Header'));
const BottomStatusBar = lazy(() => import('./components/Layout/BottomStatusBar'));
const RightContextPane = lazy(() => import('./components/Layout/RightContextPane'));

// SOC Modules
const MissionControl = lazy(() => import('./components/Modules/soc/MissionControl'));
const CommandDashboard = lazy(() => import('./components/Modules/soc/CommandDashboard'));
const SocPerformance = lazy(() => import('./components/Modules/soc/SocPerformance'));
const DigitalTwin = lazy(() => import('./components/Modules/soc/DigitalTwin'));
const GlobalAttackMap = lazy(() => import('./components/Modules/soc/GlobalAttackMap'));
const Alerts = lazy(() => import('./components/Modules/soc/AlertsWorkspace'));
const AlertLifecycle = lazy(() => import('./components/Modules/soc/AlertLifecycle'));
const InvestigationWorkspace = lazy(() => import('./components/Modules/soc/InvestigationWorkspace'));
const LogSources = lazy(() => import('./components/Modules/soc/LogSources'));
const ParserQuality = lazy(() => import('./components/Modules/soc/ParserQuality'));
const DataQuality = lazy(() => import('./components/Modules/soc/DataQuality'));
const NetworkTopology = lazy(() => import('./components/Modules/soc/NetworkTopology'));
const GeographicThreatMap = lazy(() => import('./components/Modules/soc/GeographicThreatMap'));
const ThreatHeatMap = lazy(() => import('./components/Modules/soc/ThreatHeatMap'));
const DetectionQA = lazy(() => import('./components/Modules/soc/DetectionQA'));
const MitreCoverage = lazy(() => import('./components/Modules/soc/MitreCoverage'));
const AttackPatterns = lazy(() => import('./components/Modules/soc/AttackPatterns'));
const AnomalyAnalytics = lazy(() => import('./components/Modules/soc/SocWorkspace'));
const WazuhEndpointVisibility = lazy(() => import('./components/Modules/soc/WazuhWorkspace'));
const IdentityAdMonitoring = lazy(() => import('./components/Modules/soc/IdentityAdMonitoring'));
const AssetManagement = lazy(() => import('./components/Modules/soc/AssetManagement'));
const UserRiskProfile = lazy(() => import('./components/Modules/soc/UserRiskProfile'));
const Soar = lazy(() => import('./components/Modules/soc/Soar'));
const Playbooks = lazy(() => import('./components/Modules/soc/Playbooks'));
const ResponseQueue = lazy(() => import('./components/Modules/soc/ResponseQueue'));
const ContainmentExports = lazy(() => import('./components/Modules/soc/ContainmentExports'));
const VulnerabilityExposure = lazy(() => import('./components/Modules/soc/VulnerabilityExposure'));
const SecurityPosture = lazy(() => import('./components/Modules/soc/SecurityPosture'));
const ThreatIntelligence = lazy(() => import('./components/Modules/soc/ThreatIntelligence'));
const ComplianceCenter = lazy(() => import('./components/Modules/soc/ComplianceCenter'));
const AuditEvidence = lazy(() => import('./components/Modules/soc/AuditEvidence'));
const ExecutiveManagementPack = lazy(() => import('./components/Modules/soc/ExecutiveManagementPack'));
const ManagementSignoffs = lazy(() => import('./components/Modules/soc/ManagementSignoffs'));
const BackupRestoreDr = lazy(() => import('./components/Modules/soc/BackupRestoreDr'));
const PerformanceRetentionCapacity = lazy(() => import('./components/Modules/soc/PerformanceRetentionCapacity'));
const Reports = lazy(() => import('./components/Modules/soc/ReportsEvidence'));
const UsersRbac = lazy(() => import('./components/Modules/soc/UsersRbac'));
const Settings = lazy(() => import('./components/Modules/soc/SettingsControlPlane'));
const Incidents = lazy(() => import('./components/Modules/Incidents'));
const Integrations = lazy(() => import('./components/Modules/soc/IntegrationsHealth'));
const ThreatHunting = lazy(() => import('./components/Modules/ThreatHunting'));
const Dashboard = lazy(() => import('./components/Dashboard/Dashboard'));
const ExecutiveDashboard = lazy(() => import('./components/Modules/ExecutiveDashboard'));
const DigitalForensics = lazy(() => import('./components/Modules/DigitalForensics'));
const Honeypots = lazy(() => import('./components/Modules/Honeypots'));
const CloudSecurity = lazy(() => import('./components/Modules/CloudSecurity'));
const ZeroTrust = lazy(() => import('./components/Modules/ZeroTrust'));
const Licensing = lazy(() => import('./components/Modules/Licensing'));

function getStoredUser(): AuthUser | null {
  if (typeof window === 'undefined') {
    return null;
  }

  try {
    const raw = window.localStorage.getItem('cybersoc_user');
    return raw ? JSON.parse(raw) as AuthUser : null;
  } catch {
    window.localStorage.removeItem('cybersoc_user');
    return null;
  }
}

function App() {
  const [activeModule, setActiveModule] = useState<ModuleId>('mission-control');
  const [selection, setSelection] = useState<ShellAction | null>(null);
  const [lastRefreshed, setLastRefreshed] = useState(new Date());
  const [autonomyMode, setAutonomyMode] = useState<'observe' | 'assist' | 'containment'>('assist');
  const [roleView, setRoleView] = useState<AnalystRoleView>('L1');
  const [globalSearch, setGlobalSearch] = useState('');
  const [currentUser, setCurrentUser] = useState<AuthUser | null>(() => getStoredUser());
  const [authLoading, setAuthLoading] = useState(false);
  const [authError, setAuthError] = useState('');
  const [shellStatus, setShellStatus] = useState<ShellStatusSummary>({
    criticalAlerts: 0,
    activeThreats: 0,
    sourceWarnings: 0,
    systemHealth: 'not_configured',
    dataFreshnessLabel: 'Unknown',
    latencyMs: 0,
    pollingMode: 'Polling',
  });

  useEffect(() => {
    applyTheme(getStoredTheme());
  }, []);

  useEffect(() => {
    const handleAuthChange = () => {
      setCurrentUser(getStoredUser());
    };

    window.addEventListener('cybersoc-auth-change', handleAuthChange);
    return () => window.removeEventListener('cybersoc-auth-change', handleAuthChange);
  }, []);

  useEffect(() => {
    const pathToModule: Record<string, ModuleId> = {
      '/': 'mission-control',
      '/mission': 'mission-control',
      '/command': 'command-dashboard',
      '/performance': 'soc-performance',
      '/twin': 'digital-twin',
      '/map': 'global-attack-map',
      '/alerts': 'alerts',
      '/alerts/lifecycle': 'alert-lifecycle',
      '/incidents': 'incidents',
      '/investigation': 'investigation-workspace',
      '/log-sources': 'log-sources',
      '/integrations': 'integrations',
      '/parser-quality': 'parser-quality',
      '/data-quality': 'data-quality',
      '/topology': 'network-topology',
      '/map/geographic': 'geographic-threat-map',
      '/map/heat': 'threat-heat-map',
      '/detection-qa': 'detection-qa',
      '/mitre': 'mitre-coverage',
      '/hunting': 'threat-hunting',
      '/attack-patterns': 'attack-patterns',
      '/anomalies': 'anomaly-analytics',
      '/wazuh': 'wazuh-endpoint-visibility',
      '/identity': 'identity-ad-monitoring',
      '/assets': 'asset-management',
      '/user-risk': 'user-risk-profile',
      '/soar': 'soar',
      '/playbooks': 'playbooks',
      '/response': 'response-queue',
      '/containment': 'containment-exports',
      '/vulnerability': 'vulnerability-exposure',
      '/posture': 'security-posture',
      '/intel': 'threat-intelligence',
      '/threat-intel': 'threat-intelligence',
      '/compliance': 'compliance-center',
      '/evidence': 'audit-evidence',
      '/executive': 'executive-management-pack',
      '/signoffs': 'management-signoffs',
      '/dr': 'backup-restore-dr',
      '/platform': 'performance-retention-capacity',
      '/reports': 'reports',
      '/users': 'users-rbac',
      '/settings': 'settings',
      '/cybersoc-classic': 'dashboard',
      '/forensics': 'forensics',
      '/honeypots': 'honeypots',
      '/cloud': 'cloud',
      '/zero-trust': 'zero-trust',
      '/licensing': 'licensing'
    };

    const syncModuleFromPath = () => {
      const current = pathToModule[window.location.pathname];
      if (current) {
        setActiveModule(current);
      }
    };

    syncModuleFromPath();
    window.addEventListener('popstate', syncModuleFromPath);
    return () => window.removeEventListener('popstate', syncModuleFromPath);
  }, []);

  useEffect(() => {
    if (!currentUser) {
      return;
    }

    let active = true;

    const refreshShellStatus = async () => {
      const startedAt = Date.now();

      try {
        const [mission, systemHealth, lifecycle] = await Promise.all([
          api.getSocMissionSummary(),
          api.getSocSystemHealth(),
          api.getSocAlertLifecycle(),
        ]);

        if (!active) {
          return;
        }

        const missionData = (mission.data || {}) as Record<string, unknown>;
        const missionKpis = (missionData.kpis && typeof missionData.kpis === 'object' ? missionData.kpis : {}) as Record<string, unknown>;
        const healthServices = ((systemHealth.data || {}) as Record<string, unknown>).services;
        const services = (healthServices && typeof healthServices === 'object' ? healthServices : {}) as Record<string, unknown>;
        const unhealthyService = Object.values(services).some((value) => String(value).toLowerCase() !== 'healthy');
        const warnings = mission.freshness.warnings.length + systemHealth.freshness.warnings.length + lifecycle.freshness.warnings.length;

        setShellStatus({
          criticalAlerts: Number(missionKpis.criticalHighAlerts || 0),
          activeThreats: Number(missionKpis.activeThreats || 0),
          sourceWarnings: warnings,
          systemHealth: unhealthyService ? 'degraded' : 'healthy',
          dataFreshnessLabel: mission.freshness.status,
          latencyMs: Date.now() - startedAt,
          pollingMode: '30s polling',
        });
      } catch {
        if (!active) {
          return;
        }

        setShellStatus((current) => ({
          ...current,
          systemHealth: 'degraded',
          latencyMs: Date.now() - startedAt,
        }));
      }
    };

    void refreshShellStatus();
    const interval = window.setInterval(() => {
      void refreshShellStatus();
    }, 30000);

    return () => {
      active = false;
      window.clearInterval(interval);
    };
  }, [currentUser, lastRefreshed]);

  useEffect(() => {
    const handleKeyboardShortcuts = (event: KeyboardEvent) => {
      const target = event.target as HTMLElement | null;
      const isTyping =
        target instanceof HTMLInputElement ||
        target instanceof HTMLTextAreaElement ||
        (target && target.isContentEditable);

      if (event.key === 'Escape' && selection) {
        event.preventDefault();
        setSelection(null);
        return;
      }

      if (isTyping) {
        return;
      }

      if (event.key === '/') {
        event.preventDefault();
        document.getElementById('cybersoc-global-search')?.focus();
        return;
      }

      if (event.key === '?') {
        event.preventDefault();
        setSelection({
          kind: 'command',
          title: 'Keyboard shortcuts',
          summary: 'Global CyberSOC keyboard shortcuts.',
          detail: 'Search, navigation, drawer dismissal, and list control.',
          module: activeModule,
          context: {
            search: '/ focuses global search',
            next_row: 'J moves to the next alert or list row',
            previous_row: 'K moves to the previous alert or list row',
            open_item: 'Enter opens the selected item',
            close: 'Esc closes the current drawer or context pane',
          },
        });
        return;
      }

      if (['j', 'k', 'Enter'].includes(event.key)) {
        window.dispatchEvent(new CustomEvent('cybersoc-list-navigation', { detail: { key: event.key } }));
      }
    };

    window.addEventListener('keydown', handleKeyboardShortcuts);
    return () => window.removeEventListener('keydown', handleKeyboardShortcuts);
  }, [activeModule, selection]);

  const navigate = (module: ModuleId) => {
    setActiveModule(module);
    const moduleToPath: Record<string, string> = {
      'mission-control': '/mission',
      'command-dashboard': '/command',
      'soc-performance': '/performance',
      'digital-twin': '/twin',
      'global-attack-map': '/map',
      'alerts': '/alerts',
      'alert-lifecycle': '/alerts/lifecycle',
      'incidents': '/incidents',
      'investigation-workspace': '/investigation',
      'log-sources': '/log-sources',
      'integrations': '/integrations',
      'parser-quality': '/parser-quality',
      'data-quality': '/data-quality',
      'network-topology': '/topology',
      'geographic-threat-map': '/map/geographic',
      'threat-heat-map': '/map/heat',
      'detection-qa': '/detection-qa',
      'mitre-coverage': '/mitre',
      'threat-hunting': '/hunting',
      'attack-patterns': '/attack-patterns',
      'anomaly-analytics': '/anomalies',
      'wazuh-endpoint-visibility': '/wazuh',
      'identity-ad-monitoring': '/identity',
      'asset-management': '/assets',
      'user-risk-profile': '/user-risk',
      'soar': '/soar',
      'playbooks': '/playbooks',
      'response-queue': '/response',
      'containment-exports': '/containment',
      'vulnerability-exposure': '/vulnerability',
      'security-posture': '/posture',
      'threat-intelligence': '/intel',
      'compliance-center': '/compliance',
      'audit-evidence': '/evidence',
      'executive-management-pack': '/executive',
      'management-signoffs': '/signoffs',
      'backup-restore-dr': '/dr',
      'performance-retention-capacity': '/platform',
      'reports': '/reports',
      'users-rbac': '/users',
      'settings': '/settings',
      dashboard: '/cybersoc-classic',
      executive: '/executive',
      'zero-trust': '/zero-trust',
      'threat-intel': '/threat-intel',
      forensics: '/forensics',
      assets: '/assets',
      honeypots: '/honeypots',
      compliance: '/compliance',
      cloud: '/cloud',
      users: '/users',
      licensing: '/licensing'
    };
    window.history.pushState({}, '', moduleToPath[module] || '/');
  };

  const handleRefresh = () => {
    setLastRefreshed(new Date());
    window.dispatchEvent(new Event('cybersoc-refresh'));
  };

  const handleLogin = async (email: string, password: string) => {
    setAuthLoading(true);
    setAuthError('');
    try {
      const response = await api.login(email, password);
      window.localStorage.setItem('cybersoc_user', JSON.stringify(response.user));
      setCurrentUser(response.user);
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : 'Invalid credentials');
    } finally {
      setAuthLoading(false);
    }
  };

  const shellProps: ShellProps = {
    activeModule,
    onNavigate: navigate,
    onRefresh: handleRefresh,
    onOpenDrawer: (action) => setSelection(action),
    globalSearch,
    onGlobalSearchChange: setGlobalSearch,
    roleView,
    onRoleViewChange: setRoleView,
    shellStatus,
    currentUser,
    onSignOut: () => {
      api.logout();
      window.localStorage.removeItem('cybersoc_user');
      setCurrentUser(null);
    }
  };

  if (!currentUser) return <SignInScreen onSubmit={handleLogin} loading={authLoading} error={authError} />;

  const renderModule = () => {
    switch (activeModule) {
      case 'mission-control': return <MissionControl {...shellProps} />;
      case 'command-dashboard': return <CommandDashboard />;
      case 'soc-performance': return <SocPerformance {...shellProps} />;
      case 'digital-twin': return <DigitalTwin />;
      case 'global-attack-map': return <GlobalAttackMap {...shellProps} />;
      case 'alerts': return <Alerts {...shellProps} />;
      case 'alert-lifecycle': return <AlertLifecycle {...shellProps} />;
      case 'incidents': return <Incidents {...shellProps} />;
      case 'investigation-workspace': return <InvestigationWorkspace {...shellProps} />;
      case 'log-sources': return <LogSources {...shellProps} />;
      case 'integrations': return <Integrations {...shellProps} />;
      case 'parser-quality': return <ParserQuality {...shellProps} />;
      case 'data-quality': return <DataQuality {...shellProps} />;
      case 'network-topology': return <NetworkTopology {...shellProps} />;
      case 'geographic-threat-map': return <GeographicThreatMap {...shellProps} />;
      case 'threat-heat-map': return <ThreatHeatMap {...shellProps} />;
      case 'detection-qa': return <DetectionQA {...shellProps} />;
      case 'mitre-coverage': return <MitreCoverage {...shellProps} />;
      case 'threat-hunting': return <ThreatHunting {...shellProps} />;
      case 'attack-patterns': return <AttackPatterns {...shellProps} />;
      case 'anomaly-analytics': return <AnomalyAnalytics {...shellProps} title="Anomaly Analytics" subtitle="Statistical and behavioral anomalies" endpoint="anomaly-analytics" />;
      case 'wazuh-endpoint-visibility': return <WazuhEndpointVisibility {...shellProps} />;
      case 'identity-ad-monitoring': return <IdentityAdMonitoring {...shellProps} />;
      case 'asset-management': return <AssetManagement {...shellProps} />;
      case 'assets': return <AssetManagement {...shellProps} />;
      case 'user-risk-profile': return <UserRiskProfile {...shellProps} />;
      case 'soar': return <Soar {...shellProps} />;
      case 'playbooks': return <Playbooks {...shellProps} />;
      case 'response-queue': return <ResponseQueue {...shellProps} />;
      case 'containment-exports': return <ContainmentExports {...shellProps} />;
      case 'vulnerability-exposure': return <VulnerabilityExposure {...shellProps} />;
      case 'security-posture': return <SecurityPosture {...shellProps} />;
      case 'threat-intelligence': return <ThreatIntelligence {...shellProps} />;
      case 'threat-intel': return <ThreatIntelligence {...shellProps} />;
      case 'compliance-center': return <ComplianceCenter {...shellProps} />;
      case 'audit-evidence': return <AuditEvidence {...shellProps} />;
      case 'executive-management-pack': return <ExecutiveManagementPack {...shellProps} />;
      case 'management-signoffs': return <ManagementSignoffs {...shellProps} />;
      case 'backup-restore-dr': return <BackupRestoreDr {...shellProps} />;
      case 'performance-retention-capacity': return <PerformanceRetentionCapacity {...shellProps} />;
      case 'reports': return <Reports {...shellProps} />;
      case 'users-rbac': return <UsersRbac {...shellProps} />;
      case 'users': return <UsersRbac {...shellProps} />;
      case 'settings': return <Settings {...shellProps} />;
      case 'dashboard': return <Dashboard {...shellProps} />;
      case 'executive': return <ExecutiveDashboard {...shellProps} />;
      case 'forensics': return <DigitalForensics {...shellProps} />;
      case 'honeypots': return <Honeypots {...shellProps} />;
      case 'cloud': return <CloudSecurity {...shellProps} />;
      case 'zero-trust': return <ZeroTrust {...shellProps} />;
      case 'licensing': return <Licensing {...shellProps} />;
      case 'compliance': return <ComplianceCenter {...shellProps} />;
      default: return <MissionControl {...shellProps} />;
    }
  };

  return (
    <div className="flex h-screen overflow-hidden bg-slate-950 font-sans text-slate-200 antialiased selection:bg-cyan-500/30">
      <Suspense fallback={<div className="w-72 bg-slate-900 animate-pulse" />}>
        <Sidebar {...shellProps} />
      </Suspense>

      <div className="flex flex-1 flex-col overflow-hidden relative">
        <Suspense fallback={<div className="h-16 bg-slate-900 border-b border-white/5 animate-pulse" />}>
          <Header
            {...shellProps}
            activeModule={activeModule}
            activeMode={autonomyMode}
            lastRefreshed={lastRefreshed}
            onToggleCommandPalette={() => {
              setSelection({
                kind: 'command',
                title: 'Command palette',
                summary: 'Jump to modules, investigations, reports, and live workspaces.',
                detail: 'Use sidebar navigation, global search, or keyboard shortcuts for rapid pivots.',
                module: activeModule,
              });
            }}
            onToggleMode={() => setAutonomyMode(m => m === 'observe' ? 'assist' : m === 'assist' ? 'containment' : 'observe')}
          />
        </Suspense>

        <main className="flex-1 overflow-y-auto bg-[radial-gradient(circle_at_top_right,_var(--tw-gradient-stops))] from-slate-900 via-slate-950 to-slate-950">
          <Suspense fallback={<div className="p-8"><div className="h-64 rounded-3xl bg-white/5 animate-pulse" /></div>}>
            {renderModule()}
          </Suspense>
        </main>

        <Suspense fallback={<div className="h-8 bg-slate-950 border-t border-white/5 animate-pulse" />}>
          <BottomStatusBar
            freshness={shellStatus.dataFreshnessLabel}
            latency={shellStatus.latencyMs}
            pollingMode={shellStatus.pollingMode}
            apiState={shellStatus.systemHealth}
          />
        </Suspense>
      </div>

      <Suspense fallback={null}>
        <RightContextPane
          isOpen={!!selection}
          onClose={() => setSelection(null)}
          selection={selection}
          onNavigate={navigate}
          currentUser={currentUser}
        />
      </Suspense>
    </div>
  );
}

export default App;
