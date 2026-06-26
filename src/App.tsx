import { lazy, Suspense, useEffect, useState } from 'react';
import { Bell, ChevronRight, FileText, Lock, PencilLine, Play, Plus, ShieldAlert, Sparkles, X } from 'lucide-react';
import SignInScreen from './components/Auth/SignInScreen';
import { api } from './services/api';
import type { AuthUser, JsonObject } from './types';
import type { ModuleId, ShellAction } from './types';

const Sidebar = lazy(() => import('./components/Layout/Sidebar'));
const Header = lazy(() => import('./components/Layout/Header'));
const Dashboard = lazy(() => import('./components/Dashboard/Dashboard'));
const Alerts = lazy(() => import('./components/Modules/Alerts'));
const Incidents = lazy(() => import('./components/Modules/Incidents'));
const ExecutiveDashboard = lazy(() => import('./components/Modules/ExecutiveDashboard'));
const ZeroTrust = lazy(() => import('./components/Modules/ZeroTrust'));
const ThreatIntel = lazy(() => import('./components/Modules/ThreatIntel'));
const ThreatHunting = lazy(() => import('./components/Modules/ThreatHunting'));
const DigitalForensics = lazy(() => import('./components/Modules/DigitalForensics'));
const Assets = lazy(() => import('./components/Modules/Assets'));
const Honeypots = lazy(() => import('./components/Modules/Honeypots'));
const ComplianceCenter = lazy(() => import('./components/Modules/ComplianceCenter'));
const Integrations = lazy(() => import('./components/Modules/Integrations'));
const CloudSecurity = lazy(() => import('./components/Modules/CloudSecurity'));
const UserManagement = lazy(() => import('./components/Modules/UserManagement'));
const Reports = lazy(() => import('./components/Modules/Reports'));
const Licensing = lazy(() => import('./components/Modules/Licensing'));
const Settings = lazy(() => import('./components/Modules/Settings'));

function App() {
  const [activeModule, setActiveModule] = useState<ModuleId>('dashboard');
  const [drawer, setDrawer] = useState<ShellAction | null>(null);
  const [refreshNonce, setRefreshNonce] = useState(0);
  const [lastRefreshed, setLastRefreshed] = useState(new Date());
  const [autonomyMode, setAutonomyMode] = useState<'observe' | 'assist' | 'containment'>('assist');
  const [commandOpen, setCommandOpen] = useState(false);
  const [currentUser, setCurrentUser] = useState<AuthUser | null>(null);
  const [authLoading, setAuthLoading] = useState(false);
  const [authError, setAuthError] = useState('');
  const [incidentCreating, setIncidentCreating] = useState(false);
  const [incidentNotice, setIncidentNotice] = useState('');
  const [incidentDrawerDraft, setIncidentDrawerDraft] = useState({
    title: '',
    description: '',
    severity: 'medium' as 'critical' | 'high' | 'medium' | 'low',
    status: 'open' as 'open' | 'investigating' | 'contained' | 'resolved',
    owner: '',
    assignedTo: '',
    dueAt: '',
    resolutionSummary: '',
    note: ''
  });
  const [incidentDrawerSaving, setIncidentDrawerSaving] = useState(false);
  const [incidentDrawerNoteSaving, setIncidentDrawerNoteSaving] = useState(false);

  useEffect(() => {
    let cancelled = false;

    // Optimistically paint from the cached display user, then validate the
    // session against the HttpOnly cookie (migrating any legacy localStorage
    // token in the process).
    const storedUser = window.localStorage.getItem('cybersoc_user');
    if (storedUser) {
      try {
        setCurrentUser(JSON.parse(storedUser) as AuthUser);
      } catch {
        window.localStorage.removeItem('cybersoc_user');
      }
    }

    void (async () => {
      const user = await api.restoreSession();
      if (cancelled) {
        return;
      }

      if (user) {
        setCurrentUser(user);
        window.localStorage.setItem('cybersoc_user', JSON.stringify(user));
      } else {
        setCurrentUser(null);
        window.localStorage.removeItem('cybersoc_user');
      }
    })();

    const onKeyDown = (event: KeyboardEvent) => {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
        setCommandOpen((value) => !value);
      }

      if (event.key === 'Escape') {
        setDrawer(null);
        setCommandOpen(false);
      }
    };

    window.addEventListener('keydown', onKeyDown);
    return () => {
      cancelled = true;
      window.removeEventListener('keydown', onKeyDown);
    };
  }, []);

  useEffect(() => {
    const handleAuthStorage = () => {
      const storedUser = window.localStorage.getItem('cybersoc_user');
      if (!storedUser) {
        setCurrentUser(null);
        return;
      }

      try {
        setCurrentUser(JSON.parse(storedUser) as AuthUser);
      } catch {
        setCurrentUser(null);
      }
    };

    window.addEventListener('storage', handleAuthStorage);
    window.addEventListener('cybersoc-auth-change', handleAuthStorage as EventListener);
    return () => {
      window.removeEventListener('storage', handleAuthStorage);
      window.removeEventListener('cybersoc-auth-change', handleAuthStorage as EventListener);
    };
  }, []);

  const navigate = (module: ModuleId) => {
    setActiveModule(module);
    setCommandOpen(false);
  };

  const openDrawer = (action: ShellAction) => {
    setDrawer(action);
    setCommandOpen(false);
  };

  const contextEntries = drawer?.context ? Object.entries(drawer.context).filter(([, value]) => value !== undefined && value !== null && value !== '') : [];
  const drawerEventId = typeof drawer?.context?.event_id === 'string' ? drawer.context.event_id : '';
  const drawerAlertId = typeof drawer?.context?.alert_id === 'string' ? drawer.context.alert_id : '';
  const drawerIncidentId = typeof drawer?.context?.incident_id === 'string' ? drawer.context.incident_id : '';
  const drawerHasEvent = Boolean(drawerEventId);
  const drawerHasAlert = Boolean(drawerAlertId);
  const drawerHasIncidentContext = drawerHasEvent || drawerHasAlert;
  const drawerHasIncidentRecord = Boolean(drawerIncidentId);

  useEffect(() => {
    if (!drawerIncidentId || !drawer?.context) {
      setIncidentDrawerDraft({
        title: '',
        description: '',
        severity: 'medium',
        status: 'open',
        owner: '',
        assignedTo: '',
        dueAt: '',
        resolutionSummary: '',
        note: ''
      });
      return;
    }

    const context = drawer.context;
    setIncidentDrawerDraft({
      title: typeof context.title === 'string' ? context.title : drawer.title || '',
      description: typeof context.description === 'string' ? context.description : drawer.detail || '',
      severity:
        context.severity === 'critical' || context.severity === 'high' || context.severity === 'medium' || context.severity === 'low'
          ? context.severity
          : 'medium',
      status:
        context.status === 'open' || context.status === 'investigating' || context.status === 'contained' || context.status === 'resolved'
          ? context.status
          : 'open',
      owner: typeof context.owner === 'string' ? context.owner : '',
      assignedTo: typeof context.assigned_to === 'string' ? context.assigned_to : '',
      dueAt: typeof context.due_at === 'string' ? context.due_at.slice(0, 16) : '',
      resolutionSummary: typeof context.resolution_summary === 'string' ? context.resolution_summary : '',
      note: ''
    });
  }, [drawerIncidentId, drawer]);

  function parseIncidentNotes(value: unknown) {
    if (!Array.isArray(value)) {
      return [];
    }

    return value
      .map((note) => {
        if (!note || typeof note !== 'object' || Array.isArray(note)) {
          return null;
        }

        const entry = note as Record<string, unknown>;
        const body = typeof entry.body === 'string' ? entry.body : '';
        if (!body) {
          return null;
        }

        return {
          id: typeof entry.id === 'string' ? entry.id : `note-${Date.now()}`,
          body,
          author: typeof entry.author === 'string' ? entry.author : 'SOC',
          createdAt:
            typeof entry.created_at === 'string'
              ? new Date(entry.created_at)
              : typeof entry.createdAt === 'string'
                ? new Date(entry.createdAt)
                : new Date()
        };
      })
      .filter(Boolean) as Array<{ id: string; body: string; author: string; createdAt: Date }>;
  }

  const drawerIncidentNotes = drawerIncidentId ? parseIncidentNotes(drawer?.context?.notes) : [];

  function parseIncidentStatusHistory(value: unknown) {
    if (!Array.isArray(value)) {
      return [];
    }

    return value
      .map((entry) => {
        if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
          return null;
        }

        const item = entry as Record<string, unknown>;
        const status = typeof item.status === 'string' ? item.status : '';
        if (!status) {
          return null;
        }

        return {
          id: typeof item.id === 'string' ? item.id : `status-${Date.now()}`,
          status,
          label: typeof item.label === 'string' && item.label.trim() ? item.label : status,
          timestamp:
            typeof item.timestamp === 'string'
              ? new Date(item.timestamp)
              : typeof item.timestamp === 'number'
                ? new Date(item.timestamp)
                : new Date(),
          actor: typeof item.actor === 'string' && item.actor.trim() ? item.actor : 'SOC',
          note: typeof item.note === 'string' ? item.note : ''
        };
      })
      .filter(Boolean) as Array<{ id: string; status: string; label: string; timestamp: Date; actor: string; note: string }>;
  }

  const drawerIncidentHistory = drawerIncidentId ? parseIncidentStatusHistory(drawer?.context?.status_history) : [];

  const formatRelativeTime = (date: Date) => {
    const deltaMinutes = Math.floor((Date.now() - date.getTime()) / 60000);
    if (deltaMinutes < 1) return 'just now';
    if (deltaMinutes < 60) return `${deltaMinutes}m ago`;
    const hours = Math.floor(deltaMinutes / 60);
    if (hours < 24) return `${hours}h ago`;
    const days = Math.floor(hours / 24);
    return `${days}d ago`;
  };

  const extractTimestamp = (value: unknown): number | null => {
    if (typeof value === 'string' || typeof value === 'number') {
      const time = new Date(value).getTime();
      return Number.isFinite(time) ? time : null;
    }

    return null;
  };

  const getDrawerLastActivity = () => {
    const noteEntries = Array.isArray(drawer?.context?.notes) ? drawer.context.notes : [];
    const historyEntries = Array.isArray(drawer?.context?.status_history) ? drawer.context.status_history : [];

    const noteTimes = noteEntries
      .map((note) => {
        if (!note || typeof note !== 'object' || Array.isArray(note)) {
          return null;
        }
        const entry = note as Record<string, unknown>;
        return extractTimestamp(entry.created_at ?? entry.createdAt);
      })
      .filter((value): value is number => value !== null);

    const historyTimes = historyEntries
      .map((event) => {
        if (!event || typeof event !== 'object' || Array.isArray(event)) {
          return null;
        }
        const entry = event as Record<string, unknown>;
        return extractTimestamp(entry.timestamp);
      })
      .filter((value): value is number => value !== null);

    const timestamps = [extractTimestamp(drawer?.context?.created_at), extractTimestamp(drawer?.context?.updated_at), ...noteTimes, ...historyTimes].filter((value): value is number => value !== null);

    return timestamps.length > 0 ? new Date(Math.max(...timestamps)) : new Date();
  };

  const formatSla = (value: unknown) => {
    const time = extractTimestamp(value);
    if (time === null) {
      return 'No SLA set';
    }

    const deltaHours = Math.round((time - Date.now()) / (60 * 60 * 1000));
    if (deltaHours < 0) {
      return `Overdue by ${Math.abs(deltaHours)}h`;
    }
    if (deltaHours < 24) {
      return `Due in ${deltaHours}h`;
    }
    return `Due in ${Math.round(deltaHours / 24)}d`;
  };

  const createIncidentFromDrawer = async () => {
    if (!drawerHasIncidentContext || !drawer) {
      return;
    }

    setIncidentCreating(true);
    setIncidentNotice('');

    try {
      const context = drawer.context ?? {};
      const sourceType = drawerAlertId ? 'correlated_alert' : drawerEventId ? 'threat_event' : 'manual';
      const sourceId = drawerAlertId || drawerEventId || undefined;
      const inferredTitle =
        typeof context.type === 'string' && context.type.trim()
          ? context.type.trim()
          : drawer.title && drawer.title !== 'Create incident'
            ? drawer.title
            : 'Security incident';
      const inferredDescription =
        typeof context.description === 'string' && context.description.trim()
          ? context.description.trim()
          : drawer.detail || 'Incident created from the CyberSOC alert workflow.';
      const inferredSeverity =
        context.severity === 'critical' || context.severity === 'high' || context.severity === 'medium' || context.severity === 'low'
          ? context.severity
          : 'medium';
      const tags = Array.isArray(context.indicators)
        ? context.indicators.filter((item): item is string => typeof item === 'string' && item.trim().length > 0)
        : Array.isArray(context.events)
          ? context.events.filter((item): item is string => typeof item === 'string' && item.trim().length > 0)
          : [];

      const incident = await api.createIncident({
        title: inferredTitle,
        description: inferredDescription,
        severity: inferredSeverity,
        status: 'open',
        source_type: sourceType,
        source_id: sourceId,
        owner: currentUser?.name || currentUser?.department || 'SOC',
        assigned_to: currentUser?.name || undefined,
        tags,
        context: context
      });

      setActiveModule('incidents');
        setDrawer({
        kind: 'packet',
        title: incident.incidentNumber,
        summary: 'Persisted incident record created from the alert workflow.',
        detail: incident.description,
        module: 'incidents',
        context: {
          incident_id: incident.id,
          incident_number: incident.incidentNumber,
          title: incident.title,
          severity: incident.severity,
          status: incident.status,
          source_type: incident.sourceType,
          source_id: incident.sourceId || '',
          owner: incident.owner || '',
          assigned_to: incident.assignedTo || '',
          resolution_summary: incident.resolutionSummary || '',
          due_at: incident.dueAt ? incident.dueAt.toISOString() : '',
          tags: incident.tags,
          notes: incident.notes.map((note) => ({
            id: note.id,
            body: note.body,
            author: note.author,
            created_at: note.createdAt.toISOString()
          })),
          status_history: incident.statusHistory.map((event) => ({
            id: event.id,
            status: event.status,
            label: event.label,
            timestamp: event.timestamp.toISOString(),
            actor: event.actor,
            note: event.note
          })),
          created_at: incident.createdAt.toISOString(),
          updated_at: incident.updatedAt.toISOString(),
          closed_at: incident.closedAt ? incident.closedAt.toISOString() : ''
        }
      });
      setIncidentNotice(`Created incident ${incident.incidentNumber}.`);
    } catch (error) {
      setIncidentNotice(error instanceof Error ? error.message : 'Failed to create incident');
    } finally {
      setIncidentCreating(false);
    }
  };

  const saveIncidentDrawer = async () => {
    const currentDrawer = drawer;
    if (!drawerIncidentId || !currentDrawer?.context) {
      return;
    }

    setIncidentDrawerSaving(true);
    setIncidentNotice('');

    try {
      const updated = await api.updateIncident(drawerIncidentId, {
        title: incidentDrawerDraft.title.trim(),
        description: incidentDrawerDraft.description.trim(),
        severity: incidentDrawerDraft.severity,
        status: incidentDrawerDraft.status,
        owner: incidentDrawerDraft.owner.trim() || undefined,
        assignedTo: incidentDrawerDraft.assignedTo.trim() || undefined,
        dueAt: incidentDrawerDraft.dueAt ? new Date(incidentDrawerDraft.dueAt) : null,
        resolutionSummary: incidentDrawerDraft.resolutionSummary.trim() || undefined,
        tags: Array.isArray(currentDrawer.context.tags)
          ? currentDrawer.context.tags.filter((tag): tag is string => typeof tag === 'string' && tag.trim().length > 0)
          : undefined,
        context:
          currentDrawer.context.context && typeof currentDrawer.context.context === 'object' && !Array.isArray(currentDrawer.context.context)
            ? (currentDrawer.context.context as JsonObject)
            : undefined
      });

      setDrawer({
        ...currentDrawer,
        title: updated.incidentNumber,
        summary: 'Persisted incident record with updated case details.',
        detail: updated.description,
        context: {
          incident_id: updated.id,
          incident_number: updated.incidentNumber,
          title: updated.title,
          description: updated.description,
          severity: updated.severity,
          status: updated.status,
          source_type: updated.sourceType,
          source_id: updated.sourceId || '',
          owner: updated.owner || '',
          assigned_to: updated.assignedTo || '',
          resolution_summary: updated.resolutionSummary || '',
          due_at: updated.dueAt ? updated.dueAt.toISOString() : '',
          tags: updated.tags,
          notes: updated.notes.map((note) => ({
            id: note.id,
            body: note.body,
            author: note.author,
            created_at: note.createdAt.toISOString()
          })),
          status_history: updated.statusHistory.map((event) => ({
            id: event.id,
            status: event.status,
            label: event.label,
            timestamp: event.timestamp.toISOString(),
            actor: event.actor,
            note: event.note
          })),
          created_at: updated.createdAt.toISOString(),
          updated_at: updated.updatedAt.toISOString(),
          closed_at: updated.closedAt ? updated.closedAt.toISOString() : '',
          context: updated.context
        }
      });
      setIncidentNotice(`Updated incident ${updated.incidentNumber}.`);
    } catch (error) {
      setIncidentNotice(error instanceof Error ? error.message : 'Failed to update incident');
    } finally {
      setIncidentDrawerSaving(false);
    }
  };

  const addIncidentDrawerNote = async () => {
    const currentDrawer = drawer;
    if (!drawerIncidentId || !currentDrawer?.context || !incidentDrawerDraft.note.trim()) {
      return;
    }

    setIncidentDrawerNoteSaving(true);
    setIncidentNotice('');

    try {
      const updated = await api.addIncidentNote(drawerIncidentId, {
        body: incidentDrawerDraft.note.trim(),
        author: currentUser?.name || currentUser?.email || 'SOC'
      });

      setDrawer({
        ...currentDrawer,
        title: updated.incidentNumber,
        summary: 'Persisted incident record with updated case details.',
        detail: updated.description,
        context: {
          incident_id: updated.id,
          incident_number: updated.incidentNumber,
          title: updated.title,
          description: updated.description,
          severity: updated.severity,
          status: updated.status,
          source_type: updated.sourceType,
          source_id: updated.sourceId || '',
          owner: updated.owner || '',
          assigned_to: updated.assignedTo || '',
          resolution_summary: updated.resolutionSummary || '',
          due_at: updated.dueAt ? updated.dueAt.toISOString() : '',
          tags: updated.tags,
          notes: updated.notes.map((note) => ({
            id: note.id,
            body: note.body,
            author: note.author,
            created_at: note.createdAt.toISOString()
          })),
          status_history: updated.statusHistory.map((event) => ({
            id: event.id,
            status: event.status,
            label: event.label,
            timestamp: event.timestamp.toISOString(),
            actor: event.actor,
            note: event.note
          })),
          created_at: updated.createdAt.toISOString(),
          updated_at: updated.updatedAt.toISOString(),
          closed_at: updated.closedAt ? updated.closedAt.toISOString() : '',
          context: updated.context
        }
      });

      setIncidentDrawerDraft((current) => ({ ...current, note: '' }));
      setIncidentNotice(`Added note to incident ${updated.incidentNumber}.`);
    } catch (error) {
      setIncidentNotice(error instanceof Error ? error.message : 'Failed to add incident note');
    } finally {
      setIncidentDrawerNoteSaving(false);
    }
  };

  const refresh = () => {
    setRefreshNonce((value) => value + 1);
    setLastRefreshed(new Date());
  };

  const handleLogin = async (email: string, password: string) => {
    setAuthLoading(true);
    setAuthError('');

    try {
      const session = await api.login(email, password);
      void Promise.all([
        import('./components/Layout/Sidebar'),
        import('./components/Layout/Header'),
        import('./components/Dashboard/Dashboard')
      ]);
      window.localStorage.setItem('cybersoc_user', JSON.stringify(session.user));
      setCurrentUser(session.user);
      setActiveModule('dashboard');
    } catch (error) {
      setAuthError(error instanceof Error ? error.message : 'Failed to sign in');
    } finally {
      setAuthLoading(false);
    }
  };

  const handleSignOut = () => {
    void api.logout();
    window.localStorage.removeItem('cybersoc_user');
    setCurrentUser(null);
    setCommandOpen(false);
    setDrawer(null);
    setActiveModule('dashboard');
  };

  const sharedProps = {
    activeModule,
    onNavigate: navigate,
    onOpenDrawer: openDrawer,
    onRefresh: refresh,
    onSetAutonomyMode: setAutonomyMode,
    currentUser,
    onSignOut: handleSignOut
  };

  const moduleFallback = (
    <div className="flex min-h-[42vh] items-center justify-center rounded-lg border border-soc-border bg-soc-container px-6 py-12">
      <div className="max-w-md text-center">
        <div className="text-xs font-semibold uppercase tracking-widest text-soc-blue">Loading module</div>
        <div className="mt-3 text-xl font-semibold text-soc-text">Preparing operational surface</div>
        <p className="mt-3 text-sm leading-6 text-soc-text-dim">
          The selected module is being loaded on demand so the command center starts faster.
        </p>
      </div>
    </div>
  );

  if (!currentUser) {
    return <SignInScreen onSubmit={handleLogin} loading={authLoading} error={authError} />;
  }

  const renderModule = () => {
    switch (activeModule) {
      case 'dashboard':
        return <Dashboard {...sharedProps} refreshNonce={refreshNonce} autonomyMode={autonomyMode} />;
      case 'alerts':
        return <Alerts {...sharedProps} />;
      case 'incidents':
        return <Incidents {...sharedProps} />;
      case 'executive':
        return <ExecutiveDashboard {...sharedProps} />;
      case 'zero-trust':
        return <ZeroTrust {...sharedProps} />;
      case 'threat-intel':
        return <ThreatIntel {...sharedProps} />;
      case 'threat-hunting':
        return <ThreatHunting {...sharedProps} />;
      case 'forensics':
        return <DigitalForensics {...sharedProps} />;
      case 'assets':
        return <Assets {...sharedProps} />;
      case 'honeypots':
        return <Honeypots {...sharedProps} />;
      case 'compliance':
        return <ComplianceCenter {...sharedProps} />;
      case 'integrations':
        return <Integrations {...sharedProps} />;
      case 'cloud':
        return <CloudSecurity {...sharedProps} />;
      case 'users':
        return <UserManagement {...sharedProps} />;
      case 'reports':
        return <Reports {...sharedProps} />;
      case 'licensing':
        return <Licensing {...sharedProps} />;
      case 'settings':
        return <Settings {...sharedProps} />;
      default:
        return <Dashboard {...sharedProps} refreshNonce={refreshNonce} autonomyMode={autonomyMode} />;
    }
  };

  return (
    <div className="min-h-screen overflow-hidden bg-soc-bg font-soc-sans text-soc-text">
      <div className="relative flex min-h-screen">
        <Suspense
          fallback={
            <div className="flex min-h-screen w-full items-center justify-center px-8 text-sm font-semibold uppercase tracking-widest text-soc-border-light">
              Loading command shell...
            </div>
          }
        >
          <Sidebar
            activeModule={activeModule}
            onNavigate={navigate}
            onOpenDrawer={openDrawer}
            onRefresh={refresh}
            currentUser={currentUser}
            onSignOut={handleSignOut}
          />

          <div className="flex min-w-0 flex-1 flex-col">
            <Header
              activeModule={activeModule}
              activeMode={autonomyMode}
              lastRefreshed={lastRefreshed}
              onNavigate={navigate}
              onOpenDrawer={openDrawer}
              onRefresh={refresh}
              onToggleCommandPalette={() => setCommandOpen((value) => !value)}
              onToggleMode={() =>
                setAutonomyMode((mode) => (mode === 'observe' ? 'assist' : mode === 'assist' ? 'containment' : 'observe'))
              }
              currentUser={currentUser}
              onSignOut={handleSignOut}
            />

            <main className="flex-1 overflow-y-auto p-6">
              <Suspense fallback={moduleFallback}>{renderModule()}</Suspense>
            </main>
          </div>
        </Suspense>
      </div>

      {commandOpen && (
        <div className="fixed inset-0 z-40 flex items-start justify-center bg-soc-base/80 px-4 pt-20 backdrop-blur-sm">
          <div className="w-full max-w-2xl overflow-hidden rounded-lg border border-soc-border bg-soc-surface shadow-[0_20px_60px_rgba(0,0,0,0.6)]">
            <div className="flex items-center justify-between border-b border-soc-border px-5 py-4">
              <div>
                <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-blue">Command Palette</div>
                <div className="mt-0.5 text-base font-semibold text-soc-text">Navigate modules and live actions</div>
              </div>
              <button className="rounded-lg border border-soc-border p-1.5 text-soc-text-dim transition hover:bg-soc-container hover:text-soc-text" onClick={() => setCommandOpen(false)}>
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="grid gap-2 p-4 sm:grid-cols-2">
              {[
                { label: 'Mission Control', module: 'dashboard' as ModuleId },
                { label: 'Alerts', module: 'alerts' as ModuleId },
                { label: 'Incidents', module: 'incidents' as ModuleId },
                { label: 'Executive Analytics', module: 'executive' as ModuleId },
                { label: 'Threat Intelligence', module: 'threat-intel' as ModuleId },
                { label: 'Assets & Endpoints', module: 'assets' as ModuleId },
                { label: 'Integrations', module: 'integrations' as ModuleId },
                { label: 'Settings', module: 'settings' as ModuleId }
              ].map((item) => (
                <button
                  key={item.label}
                  className="group flex h-11 items-center justify-between rounded-lg border border-soc-border bg-soc-container px-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={() => navigate(item.module)}
                >
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light transition group-hover:translate-x-0.5 group-hover:text-soc-blue" />
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {drawer && (
        <div className="fixed inset-0 z-50 flex justify-end bg-soc-base/60 backdrop-blur-sm">
          <div className="flex h-full w-full max-w-2xl flex-col border-l border-soc-border bg-soc-surface shadow-[0_0_60px_rgba(0,0,0,0.5)]">
            <div className="flex items-start justify-between border-b border-soc-border px-5 py-4">
              <div>
                <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-blue">{drawer.kind} drawer</div>
                <h3 className="mt-1 text-lg font-semibold text-soc-text">{drawer.title}</h3>
                <p className="mt-1.5 max-w-lg text-sm leading-6 text-soc-text-dim">{drawer.summary}</p>
              </div>
              <button className="rounded-lg border border-soc-border p-1.5 text-soc-text-dim transition hover:bg-soc-container hover:text-soc-text" onClick={() => setDrawer(null)}>
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="flex-1 space-y-4 overflow-y-auto px-5 py-5">
              {drawerHasIncidentRecord && (
                <div className="rounded-lg border border-soc-blue/20 bg-soc-blue/5 p-4">
                  <div className="flex items-start justify-between gap-4">
                    <div>
                      <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-blue">Incident case</div>
                      <div className="mt-1 text-lg font-semibold text-soc-text">{incidentDrawerDraft.title || drawer.title}</div>
                      <div className="mt-1.5 max-w-2xl text-sm leading-6 text-soc-text-dim">
                        {incidentDrawerDraft.description || drawer.detail || 'Persisted incident with editable case summary.'}
                      </div>
                    </div>
                    <FileText className="h-5 w-5 shrink-0 text-soc-blue" />
                  </div>
                  <div className="mt-3 flex flex-wrap gap-1.5">
                    <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-2 py-0.5 text-[11px] font-semibold uppercase tracking-wider text-soc-blue">
                      {String(drawer.context?.incident_number || drawer.title)}
                    </span>
                    <span className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[11px] font-semibold uppercase tracking-wider text-soc-text-dim">
                      {incidentDrawerDraft.status}
                    </span>
                    <span className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[11px] font-semibold uppercase tracking-wider text-soc-text-dim">
                      {drawerIncidentNotes.length} notes
                    </span>
                  </div>
                  <div className="mt-3 grid gap-2 sm:grid-cols-3">
                    <div className="rounded-lg border border-soc-border bg-soc-container p-3">
                      <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Age</div>
                      <div className="mt-1 text-sm font-medium text-soc-text">
                        {formatRelativeTime(
                          new Date(
                            extractTimestamp(drawer.context?.created_at) ??
                              extractTimestamp(drawer.context?.updated_at) ??
                              Date.now()
                          )
                        )}
                      </div>
                    </div>
                    <div className="rounded-lg border border-soc-border bg-soc-container p-3">
                      <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Last activity</div>
                      <div className="mt-1 text-sm font-medium text-soc-text">{formatRelativeTime(getDrawerLastActivity())}</div>
                    </div>
                    <div className="rounded-lg border border-soc-border bg-soc-container p-3">
                      <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">SLA</div>
                      <div className="mt-1 text-sm font-medium text-soc-text">{formatSla(drawer.context?.due_at)}</div>
                    </div>
                  </div>
                </div>
              )}

              {drawerHasIncidentRecord && (
                <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                  <div className="flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Lifecycle</div>
                      <div className="mt-0.5 text-sm font-semibold text-soc-text">Incident progression</div>
                    </div>
                    <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{drawerIncidentHistory.length} events</div>
                  </div>
                  <div className="mt-3 grid gap-2 sm:grid-cols-4">
                    {['open', 'investigating', 'contained', 'resolved'].map((status) => {
                      const matching = drawerIncidentHistory.filter((item) => item.status === status);
                      const event = matching.length > 0 ? matching[matching.length - 1] : undefined;
                      const active = incidentDrawerDraft.status === status;
                      return (
                        <div
                          key={status}
                          className={`rounded-lg border px-3 py-3 ${active ? 'border-soc-blue/30 bg-soc-blue/10' : 'border-soc-border bg-soc-surface'}`}
                        >
                          <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{status}</div>
                          <div className="mt-1.5 text-xs font-medium text-soc-text">{event ? event.actor : '—'}</div>
                          <div className="mt-1 text-[10px] text-soc-border-light">
                            {event ? event.timestamp.toLocaleString() : 'No event yet'}
                          </div>
                          {event?.note && <div className="mt-1 text-[10px] text-soc-text-dim">{event.note}</div>}
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}

              <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                <div className="flex items-center justify-between">
                  <div>
                    <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Autonomy mode</div>
                    <div className="mt-0.5 text-sm font-semibold capitalize text-soc-text">{autonomyMode}</div>
                  </div>
                  <Sparkles className="h-5 w-5 text-soc-blue" />
                </div>
                <div className="mt-3 flex flex-wrap gap-1.5">
                  <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-2 py-0.5 text-[11px] font-semibold text-soc-blue">Telemetry live</span>
                  <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[11px] font-semibold text-soc-text-dim">Last refresh {lastRefreshed.toLocaleTimeString()}</span>
                </div>
              </div>

              <div className="grid gap-3 sm:grid-cols-2">
                <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                  <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Module target</div>
                  <div className="mt-1.5 text-sm font-medium text-soc-text">{drawer.module ?? activeModule}</div>
                </div>
                <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                  <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Recommended action</div>
                  <div className="mt-1.5 text-sm font-medium text-soc-text">
                    {drawer.kind === 'approval' ? 'Review and approve' : drawer.kind === 'packet' ? 'Inspect packet trail' : 'Open operational view'}
                  </div>
                </div>
              </div>

              {!drawerHasIncidentRecord && drawer.detail && (
                <div className="rounded-lg border border-soc-border bg-soc-container p-4 text-sm leading-6 text-soc-text-dim">
                  {drawer.detail}
                </div>
              )}

              {drawerHasIncidentRecord && (
                <div className="grid gap-4 lg:grid-cols-[1.1fr_0.9fr]">
                  <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                    <div className="flex items-center justify-between">
                      <div>
                        <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Case editor</div>
                        <div className="mt-0.5 text-sm font-semibold text-soc-text">Inline summary and assignment</div>
                      </div>
                      <PencilLine className="h-4 w-4 text-soc-blue" />
                    </div>
                    <div className="mt-4 grid gap-3 sm:grid-cols-2">
                      <label className="space-y-1.5 sm:col-span-2">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Title</span>
                        <input
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.title}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, title: event.target.value }))}
                        />
                      </label>
                      <label className="space-y-1.5 sm:col-span-2">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Description</span>
                        <textarea
                          className="min-h-20 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.description}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, description: event.target.value }))}
                        />
                      </label>
                      <label className="space-y-1.5">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Severity</span>
                        <select
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.severity}
                          onChange={(event) =>
                            setIncidentDrawerDraft((current) => ({
                              ...current,
                              severity: event.target.value as 'critical' | 'high' | 'medium' | 'low'
                            }))
                          }
                        >
                          {['critical', 'high', 'medium', 'low'].map((severity) => (
                            <option key={severity} value={severity}>{severity}</option>
                          ))}
                        </select>
                      </label>
                      <label className="space-y-1.5">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Status</span>
                        <select
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.status}
                          onChange={(event) =>
                            setIncidentDrawerDraft((current) => ({
                              ...current,
                              status: event.target.value as 'open' | 'investigating' | 'contained' | 'resolved'
                            }))
                          }
                        >
                          {['open', 'investigating', 'contained', 'resolved'].map((status) => (
                            <option key={status} value={status}>{status}</option>
                          ))}
                        </select>
                      </label>
                      <label className="space-y-1.5">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Owner</span>
                        <input
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.owner}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, owner: event.target.value }))}
                        />
                      </label>
                      <label className="space-y-1.5">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Assigned to</span>
                        <input
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.assignedTo}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, assignedTo: event.target.value }))}
                        />
                      </label>
                      <label className="space-y-1.5 sm:col-span-2">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Due date</span>
                        <input
                          type="datetime-local"
                          className="h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.dueAt}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, dueAt: event.target.value }))}
                        />
                      </label>
                      <label className="space-y-1.5 sm:col-span-2">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Resolution summary</span>
                        <textarea
                          className="min-h-20 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.resolutionSummary}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, resolutionSummary: event.target.value }))}
                          placeholder="Summarize containment, remediation, and closure details."
                        />
                      </label>
                      <label className="space-y-1.5 sm:col-span-2">
                        <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Quick note</span>
                        <textarea
                          className="min-h-20 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60"
                          value={incidentDrawerDraft.note}
                          onChange={(event) => setIncidentDrawerDraft((current) => ({ ...current, note: event.target.value }))}
                          placeholder="Add an analyst note to the incident timeline."
                        />
                      </label>
                    </div>
                    <div className="mt-3 flex flex-wrap gap-2">
                      <button
                        className="inline-flex h-9 items-center justify-center gap-2 rounded-lg bg-soc-blue px-4 text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
                        disabled={incidentDrawerSaving}
                        onClick={() => { void saveIncidentDrawer(); }}
                      >
                        <PencilLine className="h-3.5 w-3.5" />
                        {incidentDrawerSaving ? 'Saving…' : 'Save case'}
                      </button>
                      <button
                        className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high disabled:cursor-not-allowed disabled:opacity-60"
                        disabled={incidentDrawerNoteSaving || !incidentDrawerDraft.note.trim()}
                        onClick={() => { void addIncidentDrawerNote(); }}
                      >
                        <Plus className="h-3.5 w-3.5 text-soc-blue" />
                        {incidentDrawerNoteSaving ? 'Adding…' : 'Add note'}
                      </button>
                    </div>
                  </div>

                  <div className="space-y-3">
                    <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                      <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Timeline</div>
                      <div className="mt-3 space-y-2">
                        {drawerIncidentNotes.length > 0 ? (
                          drawerIncidentNotes.map((note) => (
                            <div key={note.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                              <div className="flex items-center justify-between gap-3">
                                <div className="text-xs font-semibold text-soc-text">{note.author}</div>
                                <div className="font-soc-mono text-[10px] text-soc-border-light">{note.createdAt.toLocaleString()}</div>
                              </div>
                              <div className="mt-1.5 text-sm leading-6 text-soc-text-dim">{note.body}</div>
                            </div>
                          ))
                        ) : (
                          <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
                            No notes yet. Add the first analyst note.
                          </div>
                        )}
                      </div>
                    </div>

                    <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                      <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Case metadata</div>
                      <div className="mt-3 grid gap-2">
                        <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                          <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Source</div>
                          <div className="mt-1 text-sm text-soc-text">{String(drawer.context?.source_type ?? 'manual')}</div>
                        </div>
                        <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                          <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Source ID</div>
                          <div className="mt-1 break-words font-soc-mono text-xs text-soc-text">{String(drawer.context?.source_id || 'N/A')}</div>
                        </div>
                        <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                          <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Resolution</div>
                          <div className="mt-1 text-sm text-soc-text">{incidentDrawerDraft.resolutionSummary || 'No resolution summary yet.'}</div>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              )}

              {!drawerHasIncidentRecord && contextEntries.length > 0 && (
                <div className="rounded-lg border border-soc-border bg-soc-container p-4">
                  <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Related information</div>
                  <div className="mt-3 grid gap-2 sm:grid-cols-2">
                    {contextEntries.map(([key, value]) => (
                      <div key={key} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                        <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{key.replace(/_/g, ' ')}</div>
                        <div className="mt-1 break-words text-sm leading-6 text-soc-text">
                          {Array.isArray(value)
                            ? value.join(', ')
                            : typeof value === 'object'
                              ? JSON.stringify(value, null, 2)
                              : String(value)}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              <div className="rounded-lg border border-soc-blue/20 bg-soc-blue/5 p-4">
                <div className="flex items-center gap-3 text-soc-text">
                  <Lock className="h-4 w-4 text-soc-blue" />
                  <div>
                    <div className="text-sm font-semibold">Operational truthfulness</div>
                    <div className="text-xs text-soc-text-dim">Actions here update product state only. They do not fake backend operations.</div>
                  </div>
                </div>
              </div>
            </div>

            {incidentNotice && (
              <div className="border-t border-soc-border px-5 py-3 text-sm text-soc-blue">{incidentNotice}</div>
            )}

            <div
              className={`grid gap-2 border-t border-soc-border px-5 py-4 ${
                drawerHasIncidentRecord ? 'sm:grid-cols-2 lg:grid-cols-4' : drawerHasIncidentContext ? 'sm:grid-cols-2 lg:grid-cols-6' : 'sm:grid-cols-3'
              }`}
            >
              <button
                className="inline-flex h-9 items-center justify-center gap-2 rounded-lg bg-soc-blue px-4 text-sm font-semibold text-soc-base transition hover:opacity-90"
                onClick={() => {
                  if (drawer.module) navigate(drawer.module);
                  setDrawer(null);
                }}
              >
                <Play className="h-3.5 w-3.5" />
                Open Target
              </button>
              <button
                className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-container px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high"
                onClick={() => { setAutonomyMode('containment'); setDrawer(null); }}
              >
                <ShieldAlert className="h-3.5 w-3.5 text-soc-amber" />
                Contain
              </button>
              <button
                className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-container px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high"
                onClick={() => setDrawer(null)}
              >
                <Bell className="h-3.5 w-3.5 text-soc-text-dim" />
                Dismiss
              </button>
              {drawerHasIncidentContext && !drawerHasIncidentRecord && (
                <>
                  <button
                    className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-blue/20 bg-soc-blue/10 px-4 text-sm font-medium text-soc-blue transition hover:bg-soc-blue/15"
                    onClick={() => { navigate('alerts'); setDrawer(null); }}
                  >
                    <Bell className="h-3.5 w-3.5" />
                    Alerts
                  </button>
                  <button
                    className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-red/20 bg-soc-red/10 px-4 text-sm font-medium text-soc-red transition hover:bg-soc-red/15 disabled:cursor-not-allowed disabled:opacity-60"
                    disabled={incidentCreating}
                    onClick={() => { void createIncidentFromDrawer(); }}
                  >
                    <ShieldAlert className="h-3.5 w-3.5" />
                    {incidentCreating ? 'Creating…' : 'Create Incident'}
                  </button>
                  <button
                    className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-container px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high"
                    onClick={() => { navigate('forensics'); setDrawer(null); }}
                  >
                    <ShieldAlert className="h-3.5 w-3.5 text-soc-amber" />
                    Forensics
                  </button>
                </>
              )}
              {drawerHasIncidentRecord && (
                <>
                  <button
                    className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-blue/20 bg-soc-blue/10 px-4 text-sm font-medium text-soc-blue transition hover:bg-soc-blue/15"
                    onClick={() => { navigate('incidents'); setDrawer(null); }}
                  >
                    <FileText className="h-3.5 w-3.5" />
                    Incidents
                  </button>
                  <button
                    className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-container px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high"
                    onClick={() => { navigate('alerts'); setDrawer(null); }}
                  >
                    <Bell className="h-3.5 w-3.5 text-soc-text-dim" />
                    Alerts
                  </button>
                </>
              )}
            </div>
          </div>
        </div>
      )}

      {drawer && <div className="pointer-events-none fixed bottom-5 left-1/2 z-40 -translate-x-1/2 rounded-full border border-soc-border bg-soc-surface px-4 py-1.5 text-[11px] font-semibold uppercase tracking-widest text-soc-text-dim shadow-lg">Active drawer: {drawer.kind}</div>}
    </div>
  );
}

export default App;
