import { useEffect, useMemo, useState } from 'react';
import { ExternalLink, Search, ShieldAlert } from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type AlertRow = {
  id: string;
  title: string;
  severity: string;
  status: string;
  source: string | null;
  source_product?: string | null;
  rule_id?: string | null;
  rule_level?: number | null;
  timestamp?: string | null;
  asset?: string | null;
  src_ip?: string | null;
  dst_ip?: string | null;
  mitre?: Array<{ id?: string; tactic?: string | null }>;
  owner: string | null;
  createdAt: string | null;
  incidentId: string | null;
  incidentNumber: string | null;
  description: string;
  raw?: Record<string, unknown>;
  safeActions?: Record<string, { enabled: boolean; reason?: string | null }>;
};

const severityOrder = ['critical', 'high', 'medium', 'low'];

export default function AlertsWorkspace({ onNavigate, onOpenDrawer, globalSearch = '' }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [search, setSearch] = useState(globalSearch);
  const [severityFilter, setSeverityFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const [selectedIndex, setSelectedIndex] = useState(0);
  const [creatingIncidentId, setCreatingIncidentId] = useState('');
  const [startingInvestigationId, setStartingInvestigationId] = useState('');

  useEffect(() => {
    setSearch(globalSearch);
  }, [globalSearch]);

  useEffect(() => {
    void api.getSocAlertLifecycle()
      .then((response) => setPayload(response as SocEnvelope<Record<string, unknown>>))
      .catch(() => setPayload(null));
  }, []);

  const alerts = useMemo(() => {
    const data = payload?.data;
    return (data && Array.isArray(data.alerts) ? data.alerts : []) as AlertRow[];
  }, [payload]);

  const filteredAlerts = useMemo(() => {
    const query = search.trim().toLowerCase();
    return alerts
      .filter((alert) => severityFilter === 'all' || alert.severity === severityFilter)
      .filter((alert) => statusFilter === 'all' || alert.status === statusFilter)
      .filter((alert) => {
        if (!query) {
          return true;
        }

        return [alert.id, alert.title, alert.source, alert.description, alert.incidentNumber].some((value) =>
          String(value || '').toLowerCase().includes(query)
        );
      })
      .sort((left, right) => {
        return severityOrder.indexOf(left.severity) - severityOrder.indexOf(right.severity);
      });
  }, [alerts, search, severityFilter, statusFilter]);

  useEffect(() => {
    setSelectedIndex((current) => Math.min(current, Math.max(filteredAlerts.length - 1, 0)));
  }, [filteredAlerts.length]);

  useEffect(() => {
    const handleListNavigation = (event: Event) => {
      const customEvent = event as CustomEvent<{ key: string }>;
      if (!customEvent.detail || !['j', 'k', 'Enter'].includes(customEvent.detail.key)) {
        return;
      }

      if (customEvent.detail.key === 'j') {
        setSelectedIndex((current) => Math.min(current + 1, Math.max(filteredAlerts.length - 1, 0)));
      } else if (customEvent.detail.key === 'k') {
        setSelectedIndex((current) => Math.max(current - 1, 0));
      } else if (customEvent.detail.key === 'Enter') {
        const selected = filteredAlerts[selectedIndex];
        if (selected) {
          onOpenDrawer?.({
            kind: 'packet',
            title: selected.title,
            summary: selected.description || 'Alert detail',
            detail: `${selected.severity} • ${selected.status} • ${selected.source || 'unknown'}`,
            module: 'alerts',
            context: {
              alert_id: selected.id,
              incident_id: selected.incidentId || '',
              severity: selected.severity,
              status: selected.status,
              source: selected.source || '',
              asset: selected.asset || '',
              src_ip: selected.src_ip || '',
              dst_ip: selected.dst_ip || '',
              mitre: selected.mitre || [],
              raw: JSON.stringify(selected.raw || {})
            }
          });
        }
      }
    };

    window.addEventListener('cybersoc-list-navigation', handleListNavigation);
    return () => window.removeEventListener('cybersoc-list-navigation', handleListNavigation);
  }, [filteredAlerts, onOpenDrawer, selectedIndex]);

  const selectedAlert = filteredAlerts[selectedIndex] || null;
  const uniqueSources = Array.from(new Set(alerts.map((alert) => alert.source).filter(Boolean)));

  const openAlert = (alert: AlertRow) => {
    onOpenDrawer?.({
      kind: 'packet',
      title: alert.title,
      summary: alert.description || 'Alert detail',
      detail: `${alert.severity} • ${alert.status} • ${alert.source || 'unknown'}`,
      module: 'alerts',
      context: {
        alert_id: alert.id,
        incident_id: alert.incidentId || '',
        severity: alert.severity,
        status: alert.status,
        source: alert.source || '',
        asset: alert.asset || '',
        rule_id: alert.rule_id || '',
        src_ip: alert.src_ip || '',
        dst_ip: alert.dst_ip || '',
        mitre: JSON.stringify(alert.mitre || []),
        raw: JSON.stringify(alert.raw || {})
      }
    });
  };

  const startInvestigation = async (alert: AlertRow) => {
    setStartingInvestigationId(alert.id);
    try {
      const result = await api.startSocInvestigation(alert.id);
      window.localStorage.setItem('cybersoc-investigation-id', result.investigationId);
    } finally {
      setStartingInvestigationId('');
    }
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
      title="Alerts"
      subtitle="Queue, search, severity and status triage, and safe escalation into investigation or incident handling."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          {filteredAlerts.length} visible alerts
        </span>
      </div>

      <div className="grid gap-4 lg:grid-cols-[1.15fr_0.85fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-lg font-semibold text-white">Alert Queue</h3>
              <p className="mt-1 text-sm text-slate-400">Use search, filters, J/K, and Enter to move through the queue.</p>
            </div>
            <ShieldAlert className="h-5 w-5 text-cyan-300" />
          </div>

          <div className="mb-4 grid gap-3 md:grid-cols-4">
            <label className="md:col-span-2">
              <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">Search</span>
              <div className="relative">
                <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500" />
                <input
                  value={search}
                  onChange={(event) => setSearch(event.target.value)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/50 py-3 pl-10 pr-4 text-sm text-white outline-none transition focus:border-cyan-400/30"
                  placeholder="Alert ID, title, source, incident"
                />
              </div>
            </label>
            <label>
              <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">Severity</span>
              <select
                value={severityFilter}
                onChange={(event) => setSeverityFilter(event.target.value)}
                className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/30"
              >
                <option value="all">All</option>
                {severityOrder.map((severity) => <option key={severity} value={severity}>{severity}</option>)}
              </select>
            </label>
            <label>
              <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">Status</span>
              <select
                value={statusFilter}
                onChange={(event) => setStatusFilter(event.target.value)}
                className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/30"
              >
                <option value="all">All</option>
                {Array.from(new Set(alerts.map((alert) => alert.status))).map((status) => <option key={status} value={status}>{status}</option>)}
              </select>
            </label>
          </div>

          <div className="mb-4 flex flex-wrap gap-2">
            {uniqueSources.slice(0, 8).map((source) => (
              <button
                key={source || 'unknown'}
                className="rounded-full border border-white/10 bg-white/5 px-3 py-1.5 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:bg-white/10"
                onClick={() => setSearch(String(source))}
              >
                {source}
              </button>
            ))}
          </div>

          <div className="overflow-x-auto">
            <table className="w-full min-w-[760px]">
              <thead>
                <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                  <th className="px-3 py-3">Alert</th>
                  <th className="px-3 py-3">Severity</th>
                  <th className="px-3 py-3">Status</th>
                  <th className="px-3 py-3">Source</th>
                  <th className="px-3 py-3">Created</th>
                  <th className="px-3 py-3">Incident</th>
                </tr>
              </thead>
              <tbody>
                {filteredAlerts.map((alert, index) => (
                  <tr
                    key={alert.id}
                    className={`cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5 ${index === selectedIndex ? 'bg-cyan-400/10' : ''}`}
                    onClick={() => {
                      setSelectedIndex(index);
                      openAlert(alert);
                    }}
                  >
                    <td className="px-3 py-3">
                      <div className="font-medium text-white">{alert.title}</div>
                      <div className="text-xs text-slate-500">{alert.id}</div>
                    </td>
                    <td className="px-3 py-3">{alert.severity}</td>
                    <td className="px-3 py-3">{alert.status}</td>
                    <td className="px-3 py-3">{alert.source_product || alert.source || 'Unknown'}</td>
                    <td className="px-3 py-3">{alert.createdAt || alert.timestamp ? new Date(String(alert.createdAt || alert.timestamp)).toLocaleString() : 'Unknown'}</td>
                    <td className="px-3 py-3">{alert.incidentNumber || 'Unlinked'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <h3 className="text-lg font-semibold text-white">Selected Alert</h3>
            {!selectedAlert ? (
              <div className="mt-4 rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                No alert matches the current filters.
              </div>
            ) : (
              <div className="mt-4 space-y-3">
                <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-xs uppercase tracking-[0.18em] text-slate-500">{selectedAlert.id}</div>
                  <div className="mt-2 text-xl font-semibold text-white">{selectedAlert.title}</div>
                  <div className="mt-2 text-sm text-slate-300">{selectedAlert.description || 'No description available.'}</div>
                  <div className="mt-3 grid gap-2 text-xs text-slate-400 md:grid-cols-2">
                    <div>Asset: {selectedAlert.asset || 'Unknown'}</div>
                    <div>Rule: {selectedAlert.rule_id || 'Unknown'} {selectedAlert.rule_level != null ? `(level ${selectedAlert.rule_level})` : ''}</div>
                    <div>Source IP: {selectedAlert.src_ip || 'Not present'}</div>
                    <div>Destination IP: {selectedAlert.dst_ip || 'Not present'}</div>
                    <div>MITRE: {selectedAlert.mitre?.length ? selectedAlert.mitre.map((item) => item.id).filter(Boolean).join(', ') : 'No technique mapping'}</div>
                    <div>Event time: {selectedAlert.timestamp ? new Date(selectedAlert.timestamp).toLocaleString() : 'Unknown'}</div>
                  </div>
                </div>

                <button
                  className="flex w-full items-center justify-center gap-2 rounded-2xl bg-cyan-400 px-4 py-3 text-sm font-medium text-slate-950 transition hover:bg-cyan-300"
                  disabled={startingInvestigationId === selectedAlert.id}
                  onClick={() => void startInvestigation(selectedAlert)}
                >
                  <ExternalLink className="h-4 w-4" />
                  {startingInvestigationId === selectedAlert.id ? 'Starting investigation...' : 'Start Investigation'}
                </button>

                <button
                  className={`w-full rounded-2xl border px-4 py-3 text-sm font-medium transition ${
                    selectedAlert.safeActions?.createIncident?.enabled !== false
                      ? 'border-white/10 bg-white/5 text-white hover:bg-white/10'
                      : 'cursor-not-allowed border-white/10 bg-slate-950/40 text-slate-500'
                  }`}
                  disabled={selectedAlert.safeActions?.createIncident?.enabled === false || creatingIncidentId === selectedAlert.id}
                  onClick={() => void createIncident(selectedAlert)}
                >
                  {selectedAlert.safeActions?.createIncident?.enabled !== false
                    ? creatingIncidentId === selectedAlert.id ? 'Creating incident...' : 'Create / Link Incident'
                    : selectedAlert.safeActions?.createIncident?.reason || 'Workflow metadata unavailable'}
                </button>

                {['triage', 'assignOwner', 'suppressRequest', 'closeRequest'].map((key) => (
                  <div key={key} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                    <div className="text-sm font-medium text-white">{key}</div>
                    <div className="mt-2 text-sm text-slate-400">{selectedAlert.safeActions?.[key]?.reason || 'Workflow state requires persisted analyst action evidence'}</div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
