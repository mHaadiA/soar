import { useEffect, useMemo, useState } from 'react';
import { Bell, FileWarning, ShieldCheck } from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type TimelineEntry = {
  stage: string;
  timestamp: string | null;
  note?: string;
};

type AlertRow = {
  id: string;
  title: string;
  severity: string;
  status: string;
  source: string | null;
  owner: string | null;
  createdAt: string | null;
  incidentId: string | null;
  incidentNumber: string | null;
  description: string;
  safeActions: Record<string, { enabled: boolean; reason?: string }>;
  timeline?: TimelineEntry[];
  mitreTactic?: string;
  mitreTechnique?: string;
};

const lifecycleColumns = [
  { id: 'open', label: 'Open' },
  { id: 'triaged', label: 'Triaged' },
  { id: 'investigating', label: 'Investigating' },
  { id: 'contained', label: 'Contained' },
  { id: 'resolved', label: 'Resolved' },
  { id: 'suppressed_false_positive', label: 'Suppressed / False Positive' },
] as const;

export default function AlertLifecycle({ onNavigate, onOpenDrawer }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [selectedAlertId, setSelectedAlertId] = useState('');
  const [creatingIncidentId, setCreatingIncidentId] = useState('');

  useEffect(() => {
    void api.getSocAlertLifecycle().then((response) => {
      setPayload(response as SocEnvelope<Record<string, unknown>>);
      const payload = (
        response.data &&
        typeof response.data === 'object' &&
        !Array.isArray(response.data)
          ? response.data
          : {}
      ) as { alerts?: AlertRow[] };

      const alerts = Array.isArray(payload.alerts) ? payload.alerts : [];
      setSelectedAlertId(alerts[0]?.id || '');
    }).catch(() => setPayload(null));
  }, []);

  const alerts = useMemo(() => {
    const data = payload?.data;
    return (data && Array.isArray(data.alerts) ? data.alerts : []) as AlertRow[];
  }, [payload]);
  const selectedAlert = alerts.find((alert) => alert.id === selectedAlertId) || alerts[0] || null;

  const grouped = useMemo(() => {
    return lifecycleColumns.map((column) => ({
      ...column,
      alerts: alerts.filter((alert) => alert.status === column.id)
    }));
  }, [alerts]);

  const openAlert = (alert: AlertRow) => {
    setSelectedAlertId(alert.id);
    onOpenDrawer?.({
      kind: 'packet',
      title: alert.title,
      summary: alert.description || 'Alert lifecycle detail',
      detail: `${alert.severity} • ${alert.status} • ${alert.source || 'unknown'}`,
      module: 'alert-lifecycle',
      context: {
        alert_id: alert.id,
        incident_id: alert.incidentId || '',
        severity: alert.severity,
        status: alert.status,
        source: alert.source || ''
      }
    });
  };

  const startInvestigation = (alert: AlertRow) => {
    window.localStorage.setItem('cybersoc-investigation-alert-id', alert.id);
    onNavigate?.('investigation-workspace');
  };

  const createIncident = async (alert: AlertRow) => {
    setCreatingIncidentId(alert.id);
    try {
      await api.createSocIncidentFromAlert(alert.id);
      const refreshed = await api.getSocAlertLifecycle();
      setPayload(refreshed as SocEnvelope<Record<string, unknown>>);
      onNavigate?.('incidents');
    } finally {
      setCreatingIncidentId('');
    }
  };

  return (
    <WorkspaceShell
      title="Alert Lifecycle"
      subtitle="Board-driven lifecycle view with real queue counts, drilldown cards, safe action gating, and timeline context."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          {payload?.freshness.status || 'empty'}
        </span>
      </div>

      <div className="grid gap-4 xl:grid-cols-6">
        {grouped.map((column) => (
          <div key={column.id} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-4">
            <div className="text-xs uppercase tracking-[0.22em] text-slate-400">{column.label}</div>
            <div className="mt-3 text-3xl font-semibold text-white">{column.alerts.length}</div>
          </div>
        ))}
      </div>

      <section className="overflow-x-auto rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
        <div className="mb-4 flex items-center justify-between">
          <div>
            <h3 className="text-lg font-semibold text-white">Lifecycle Board</h3>
            <p className="mt-1 text-sm text-slate-400">Click any card to open the alert detail context pane.</p>
          </div>
          <Bell className="h-5 w-5 text-cyan-300" />
        </div>
        <div className="grid min-w-[1200px] gap-4 xl:grid-cols-6">
          {grouped.map((column) => (
            <div key={column.id} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
              <div className="mb-3 flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.18em] text-slate-500">{column.label}</div>
                <div className="rounded-full border border-white/10 bg-white/5 px-2 py-1 text-xs text-slate-300">{column.alerts.length}</div>
              </div>
              <div className="space-y-3">
                {column.alerts.length ? column.alerts.map((alert) => (
                  <button
                    key={alert.id}
                    className={`w-full rounded-2xl border px-3 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10 ${
                      selectedAlertId === alert.id ? 'border-cyan-400/30 bg-cyan-400/10' : 'border-white/10 bg-white/[0.03]'
                    }`}
                    onClick={() => openAlert(alert)}
                  >
                    <div className="text-sm font-medium text-white">{alert.title}</div>
                    <div className="mt-2 text-xs uppercase tracking-[0.18em] text-slate-500">
                      {alert.severity} · {alert.source || 'unknown'}
                      {alert.mitreTactic && <span className="block mt-1 text-cyan-400">Tactic: {alert.mitreTactic}</span>}
                    </div>
                    <div className="mt-2 text-xs text-slate-400">{alert.incidentNumber || 'No linked case'}</div>
                  </button>
                )) : (
                  <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-3 py-6 text-center text-xs uppercase tracking-[0.18em] text-slate-500">
                    Empty
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      </section>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_0.9fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center gap-3">
            <ShieldCheck className="h-5 w-5 text-emerald-300" />
            <h3 className="text-lg font-semibold text-white">Lifecycle Timeline</h3>
          </div>
          {selectedAlert?.timeline?.length ? (
            <div className="space-y-3">
              {selectedAlert.timeline.map((item, index) => (
                <div key={`${item.stage}-${index}`} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-sm font-medium text-white">{item.stage}</div>
                  <div className="mt-1 text-xs uppercase tracking-[0.18em] text-slate-500">{item.timestamp ? new Date(item.timestamp).toLocaleString() : 'Awaiting stage transition'}</div>
                  {item.note ? <div className="mt-2 text-sm text-slate-300">{item.note}</div> : null}
                </div>
              ))}
            </div>
          ) : (
            <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
              No lifecycle timeline is available for the selected alert.
            </div>
          )}
        </section>

        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <FileWarning className="h-5 w-5 text-amber-300" />
              <h3 className="text-lg font-semibold text-white">Safe Actions</h3>
            </div>
            {!selectedAlert ? (
              <div className="mt-4 rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                Select an alert to view its allowed actions.
              </div>
            ) : (
              <div className="mt-4 space-y-3">
                <button
                  className="w-full rounded-2xl bg-cyan-400 px-4 py-3 text-sm font-medium text-slate-950 transition hover:bg-cyan-300"
                  onClick={() => startInvestigation(selectedAlert)}
                >
                  Start Investigation
                </button>
                <button
                  className={`w-full rounded-2xl border px-4 py-3 text-sm font-medium transition ${
                    selectedAlert.safeActions.createIncident?.enabled
                      ? 'border-white/10 bg-white/5 text-white hover:bg-white/10'
                      : 'cursor-not-allowed border-white/10 bg-slate-950/40 text-slate-500'
                  }`}
                  disabled={!selectedAlert.safeActions.createIncident?.enabled || creatingIncidentId === selectedAlert.id}
                  onClick={() => void createIncident(selectedAlert)}
                >
                  {selectedAlert.safeActions.createIncident?.enabled
                    ? creatingIncidentId === selectedAlert.id ? 'Creating incident...' : 'Create / Link Incident'
                    : selectedAlert.safeActions.createIncident?.reason || 'Workflow metadata unavailable'}
                </button>
                {['triaged', 'investigating', 'resolved', 'suppressed_false_positive'].map((status) => (
                  <button
                    key={status}
                    className="w-full rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10"
                    onClick={async () => {
                      try {
                        const note = prompt('Add triage note (optional):');
                        await api.triageSocAlert(selectedAlert.id, { status, note });
                        const refreshed = await api.getSocAlertLifecycle();
                        setPayload(refreshed as SocEnvelope<Record<string, unknown>>);
                      } catch {
                        alert('Triage update failed');
                      }
                    }}
                  >
                    Mark as {status.replace('_', ' ')}
                  </button>
                ))}
              </div>
            )}
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
