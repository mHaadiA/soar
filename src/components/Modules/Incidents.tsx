import { useEffect, useMemo, useState } from 'react';
import { AlertTriangle, Clock, FileText, PencilLine, Plus, Target, Users, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import type { Incident, ShellProps } from '../../types';

function SeverityBadge({ severity }: { severity: Incident['severity'] }) {
  const cls = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{severity}</span>;
}

function StatusBadge({ status }: { status: Incident['status'] }) {
  const cls = status === 'open'
    ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
    : status === 'investigating'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : status === 'contained'
        ? 'border-violet-400/30 bg-violet-400/10 text-violet-400'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{status}</span>;
}

function severityDot(s: Incident['severity']) {
  return s === 'critical' ? 'bg-soc-red' : s === 'high' ? 'bg-soc-amber' : s === 'medium' ? 'bg-soc-blue' : 'bg-emerald-400';
}

export default function Incidents({ onNavigate, onOpenDrawer, currentUser }: ShellProps) {
  const [incidents, setIncidents] = useState<Incident[]>([]);
  const [loading, setLoading] = useState(true);
  const [savingId, setSavingId] = useState('');
  const [statusUpdatingId, setStatusUpdatingId] = useState('');
  const [noteSavingId, setNoteSavingId] = useState('');
  const [selectedIncidentId, setSelectedIncidentId] = useState('');
  const [draft, setDraft] = useState({
    title: '', description: '', severity: 'medium' as Incident['severity'],
    status: 'open' as Incident['status'], owner: '', assignedTo: '',
    dueAt: '', resolutionSummary: '', tags: '', note: ''
  });

  const fetchData = async () => {
    setLoading(true);
    try {
      const data = await api.getIncidents();
      setIncidents(data);
      setSelectedIncidentId((current) => {
        if (current && data.some((i) => i.id === current)) return current;
        return data[0]?.id ?? '';
      });
    } catch (error) {
      console.error('Error fetching incidents:', error);
      setIncidents([]);
      setSelectedIncidentId('');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => { void fetchData(); }, []);

  const counts = useMemo(() => ({
    open: incidents.filter((i) => i.status === 'open').length,
    investigating: incidents.filter((i) => i.status === 'investigating').length,
    contained: incidents.filter((i) => i.status === 'contained').length,
    resolved: incidents.filter((i) => i.status === 'resolved').length
  }), [incidents]);

  const selectedIncident = incidents.find((i) => i.id === selectedIncidentId) ?? incidents[0] ?? null;

  useEffect(() => {
    if (!selectedIncident) return;
    setDraft({
      title: selectedIncident.title, description: selectedIncident.description,
      severity: selectedIncident.severity, status: selectedIncident.status,
      owner: selectedIncident.owner || '', assignedTo: selectedIncident.assignedTo || '',
      dueAt: selectedIncident.dueAt ? selectedIncident.dueAt.toISOString().slice(0, 16) : '',
      resolutionSummary: selectedIncident.resolutionSummary || '',
      tags: selectedIncident.tags.join(', '), note: ''
    });
  }, [selectedIncident?.id]);

  const formatRelativeTime = (date: Date) => {
    const dm = Math.floor((Date.now() - date.getTime()) / 60000);
    if (dm < 1) return 'just now';
    if (dm < 60) return `${dm}m ago`;
    const h = Math.floor(dm / 60);
    if (h < 24) return `${h}h ago`;
    return `${Math.floor(h / 24)}d ago`;
  };

  const formatSla = (incident: Incident) => {
    if (!incident.dueAt) return 'No SLA';
    const dh = Math.round((incident.dueAt.getTime() - Date.now()) / (60 * 60 * 1000));
    if (dh < 0) return `Overdue ${Math.abs(dh)}h`;
    if (dh < 24) return `Due in ${dh}h`;
    return `Due in ${Math.round(dh / 24)}d`;
  };

  const slaColor = (incident: Incident) => {
    if (!incident.dueAt) return 'text-soc-border-light';
    const dh = (incident.dueAt.getTime() - Date.now()) / (60 * 60 * 1000);
    if (dh < 0) return 'text-soc-red';
    if (dh < 24) return 'text-soc-amber';
    return 'text-emerald-400';
  };

  const openIncidentDrawer = (incident: Incident) => {
    onOpenDrawer?.({
      kind: 'packet', title: incident.incidentNumber,
      summary: 'Inspect persisted incident details and context.',
      detail: `${incident.title} · ${incident.severity} · ${incident.status}`,
      module: 'incidents',
      context: {
        incident_id: incident.id, incident_number: incident.incidentNumber,
        title: incident.title, description: incident.description,
        severity: incident.severity, status: incident.status,
        source_type: incident.sourceType, source_id: incident.sourceId || '',
        owner: incident.owner || '', assigned_to: incident.assignedTo || '',
        resolution_summary: incident.resolutionSummary || '',
        due_at: incident.dueAt ? incident.dueAt.toISOString() : '',
        tags: incident.tags,
        notes: incident.notes.map((n) => ({ id: n.id, body: n.body, author: n.author, created_at: n.createdAt.toISOString() })),
        created_at: incident.createdAt.toISOString(), updated_at: incident.updatedAt.toISOString(),
        closed_at: incident.closedAt ? incident.closedAt.toISOString() : '',
        context: incident.context
      }
    });
  };

  const handleStatusChange = async (incident: Incident, status: Incident['status']) => {
    setStatusUpdatingId(incident.id);
    try {
      const updated = await api.updateIncidentStatus(incident.id, status);
      setIncidents((c) => c.map((i) => i.id === updated.id ? updated : i));
      setSelectedIncidentId(updated.id);
    } catch (error) {
      console.error('Failed to update incident status:', error);
    } finally {
      setStatusUpdatingId('');
    }
  };

  const handleSave = async () => {
    if (!selectedIncident) return;
    setSavingId(selectedIncident.id);
    try {
      const updated = await api.updateIncident(selectedIncident.id, {
        title: draft.title.trim(), description: draft.description.trim(),
        severity: draft.severity, status: draft.status,
        owner: draft.owner.trim() || undefined, assignedTo: draft.assignedTo.trim() || undefined,
        dueAt: draft.dueAt ? new Date(draft.dueAt) : null,
        resolutionSummary: draft.resolutionSummary.trim() || undefined,
        tags: draft.tags.split(/[\n,]/).map((t) => t.trim()).filter(Boolean),
        context: selectedIncident.context
      });
      setIncidents((c) => c.map((i) => i.id === updated.id ? updated : i));
      setSelectedIncidentId(updated.id);
    } catch (error) {
      console.error('Failed to save incident:', error);
    } finally {
      setSavingId('');
    }
  };

  const handleAddNote = async () => {
    if (!selectedIncident || !draft.note.trim()) return;
    setNoteSavingId(selectedIncident.id);
    try {
      const updated = await api.addIncidentNote(selectedIncident.id, {
        body: draft.note.trim(), author: currentUser?.name || currentUser?.email || 'SOC'
      });
      setIncidents((c) => c.map((i) => i.id === updated.id ? updated : i));
      setSelectedIncidentId(updated.id);
      setDraft((c) => ({ ...c, note: '' }));
    } catch (error) {
      console.error('Failed to add incident note:', error);
    } finally {
      setNoteSavingId('');
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';
  const inputCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const selectCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const textareaCls = 'min-h-20 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Incidents</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Persisted security incidents — alert-linked, manually created, or from threat events.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Create incident', summary: 'Open the incident response drawer.', detail: 'Use an alert, event, or manual workflow.', module: 'incidents' })}
        >
          <Plus className="h-3.5 w-3.5" /> Create Incident
        </button>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total', value: incidents.length, icon: FileText, accent: 'text-soc-blue' },
          { label: 'Open', value: counts.open, icon: AlertTriangle, accent: 'text-soc-red' },
          { label: 'Investigating', value: counts.investigating, icon: Target, accent: 'text-soc-amber' },
          { label: 'Resolved', value: counts.resolved, icon: Users, accent: 'text-emerald-400' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <div key={stat.label} className={`${card} p-4`}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </div>
          );
        })}
      </div>

      {/* Main grid */}
      <div className="grid gap-4 xl:grid-cols-[1.4fr_0.8fr]">
        {/* Incident register table */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Incident Register</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click a row to inspect and edit its lifecycle</div>
            </div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('alerts')}
            >Open alerts</button>
          </div>
          {loading ? (
            <div className="p-8 text-center text-sm text-soc-border-light">Loading incidents…</div>
          ) : incidents.length === 0 ? (
            <div className="m-4 rounded-lg border border-dashed border-soc-border bg-soc-surface p-8 text-center text-sm text-soc-border-light">
              No incidents yet. Create one from Alerts, an event drawer, or this module.
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full">
                <thead>
                  <tr className="border-b border-soc-border">
                    {['Incident', 'Severity', 'Status', 'Owner', 'SLA', 'Actions'].map((h) => (
                      <th key={h} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {incidents.map((incident) => {
                    const isSelected = incident.id === selectedIncidentId;
                    return (
                      <tr
                        key={incident.id}
                        className={`h-9 cursor-pointer border-b border-soc-border/50 transition ${isSelected ? 'border-l-2 border-l-soc-blue bg-soc-blue/5' : 'hover:bg-soc-container-high'}`}
                        onClick={() => { setSelectedIncidentId(incident.id); openIncidentDrawer(incident); }}
                      >
                        <td className={`py-2 ${isSelected ? 'pl-3 pr-4' : 'px-4'}`}>
                          <div className="flex items-center gap-2">
                            <span className={`h-2 w-2 shrink-0 rounded-full ${severityDot(incident.severity)}`} />
                            <div>
                              <div className="font-soc-mono text-[11px] font-semibold text-soc-blue">{incident.incidentNumber}</div>
                              <div className="max-w-[160px] truncate text-xs text-soc-text-dim">{incident.title}</div>
                            </div>
                          </div>
                        </td>
                        <td className="px-4 py-2"><SeverityBadge severity={incident.severity} /></td>
                        <td className="px-4 py-2"><StatusBadge status={incident.status} /></td>
                        <td className="px-4 py-2 text-xs text-soc-text-dim">{incident.owner || 'Unassigned'}</td>
                        <td className="px-4 py-2">
                          <span className={`font-soc-mono text-[11px] font-semibold ${slaColor(incident)}`}>{formatSla(incident)}</span>
                        </td>
                        <td className="px-4 py-2">
                          <div className="flex gap-1">
                            <button
                              className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                              onClick={(e) => { e.stopPropagation(); setSelectedIncidentId(incident.id); openIncidentDrawer(incident); }}
                            >Open</button>
                            {incident.status !== 'investigating' && (
                              <button
                                className="rounded border border-soc-amber/30 bg-soc-amber/10 px-2 py-0.5 text-[10px] font-semibold text-soc-amber transition hover:bg-soc-amber/15 disabled:opacity-60"
                                disabled={statusUpdatingId === incident.id}
                                onClick={(e) => { e.stopPropagation(); void handleStatusChange(incident, 'investigating'); }}
                              >Investigate</button>
                            )}
                            {incident.status !== 'resolved' && (
                              <button
                                className="rounded border border-emerald-400/30 bg-emerald-400/10 px-2 py-0.5 text-[10px] font-semibold text-emerald-400 transition hover:bg-emerald-400/15 disabled:opacity-60"
                                disabled={statusUpdatingId === incident.id}
                                onClick={(e) => { e.stopPropagation(); void handleStatusChange(incident, 'resolved'); }}
                              >Resolve</button>
                            )}
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Right panel: detail + lifecycle + timeline */}
        <div className="space-y-3">
          {/* Incident detail editor */}
          <div className={`${card} p-4`}>
            <div className="mb-3 flex items-center justify-between">
              <div>
                <div className="text-sm font-semibold text-soc-text">Incident Detail</div>
                <div className="mt-0.5 text-xs text-soc-text-dim">Selected incident editor</div>
              </div>
              <PencilLine className="h-4 w-4 text-soc-blue" />
            </div>

            {!selectedIncident ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
                Select an incident to edit.
              </div>
            ) : (
              <div className="space-y-3">
                {/* Incident header */}
                <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                  <div className="font-soc-mono text-[11px] font-semibold text-soc-blue">{selectedIncident.incidentNumber}</div>
                  <div className="mt-1 text-sm font-semibold text-soc-text">{selectedIncident.title}</div>
                  <div className="mt-1 text-xs leading-5 text-soc-text-dim">{selectedIncident.description}</div>
                  <div className="mt-2 flex flex-wrap gap-1.5">
                    <SeverityBadge severity={selectedIncident.severity} />
                    <StatusBadge status={selectedIncident.status} />
                    <span className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-border-light">
                      {selectedIncident.notes.length} notes
                    </span>
                    <span className={`text-[10px] font-semibold ${slaColor(selectedIncident)}`}>
                      {formatSla(selectedIncident)}
                    </span>
                  </div>
                </div>

                {/* Form fields */}
                <div className="grid gap-2 sm:grid-cols-2">
                  <label className="space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Owner</span>
                    <input className={inputCls} value={draft.owner} onChange={(e) => setDraft((c) => ({ ...c, owner: e.target.value }))} />
                  </label>
                  <label className="space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Assigned to</span>
                    <input className={inputCls} value={draft.assignedTo} onChange={(e) => setDraft((c) => ({ ...c, assignedTo: e.target.value }))} />
                  </label>
                  <label className="space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Severity</span>
                    <select className={selectCls} value={draft.severity} onChange={(e) => setDraft((c) => ({ ...c, severity: e.target.value as Incident['severity'] }))}>
                      {['critical', 'high', 'medium', 'low'].map((s) => <option key={s} value={s}>{s}</option>)}
                    </select>
                  </label>
                  <label className="space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Status</span>
                    <select className={selectCls} value={draft.status} onChange={(e) => setDraft((c) => ({ ...c, status: e.target.value as Incident['status'] }))}>
                      {['open', 'investigating', 'contained', 'resolved'].map((s) => <option key={s} value={s}>{s}</option>)}
                    </select>
                  </label>
                  <label className="col-span-2 space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Tags</span>
                    <input className={inputCls} value={draft.tags} onChange={(e) => setDraft((c) => ({ ...c, tags: e.target.value }))} placeholder="syslog, vpn" />
                  </label>
                  <label className="col-span-2 space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Resolution summary</span>
                    <textarea className={textareaCls} value={draft.resolutionSummary} onChange={(e) => setDraft((c) => ({ ...c, resolutionSummary: e.target.value }))} placeholder="Summarize containment and closure." />
                  </label>
                  <label className="col-span-2 space-y-1">
                    <span className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Add note</span>
                    <textarea className={textareaCls} value={draft.note} onChange={(e) => setDraft((c) => ({ ...c, note: e.target.value }))} placeholder="Add analyst note to case timeline." />
                  </label>
                </div>

                <div className="flex flex-wrap gap-2">
                  <button
                    className="flex h-9 items-center gap-1.5 rounded-lg bg-soc-blue px-4 text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
                    disabled={savingId === selectedIncident.id}
                    onClick={() => void handleSave()}
                  >
                    <PencilLine className="h-3.5 w-3.5" />
                    {savingId === selectedIncident.id ? 'Saving…' : 'Save case'}
                  </button>
                  <button
                    className="flex h-9 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-surface px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high disabled:cursor-not-allowed disabled:opacity-60"
                    disabled={noteSavingId === selectedIncident.id || !draft.note.trim()}
                    onClick={() => void handleAddNote()}
                  >
                    <Plus className="h-3.5 w-3.5 text-soc-blue" />
                    {noteSavingId === selectedIncident.id ? 'Adding…' : 'Add note'}
                  </button>
                  <button
                    className="flex h-9 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-surface px-3 text-sm font-medium text-soc-text transition hover:bg-soc-container-high"
                    onClick={() => openIncidentDrawer(selectedIncident)}
                  >
                    <FileText className="h-3.5 w-3.5 text-soc-blue" />
                    Drawer
                  </button>
                </div>
              </div>
            )}
          </div>

          {/* Lifecycle counts */}
          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Lifecycle</div>
              <Clock className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="grid grid-cols-2 gap-2">
              {[
                { label: 'Open', value: counts.open, color: 'text-soc-blue' },
                { label: 'Investigating', value: counts.investigating, color: 'text-soc-amber' },
                { label: 'Contained', value: counts.contained, color: 'text-violet-400' },
                { label: 'Resolved', value: counts.resolved, color: 'text-emerald-400' }
              ].map((s) => (
                <div key={s.label} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                  <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{s.label}</div>
                  <div className={`mt-1 text-xl font-semibold ${s.color}`}>{s.value}</div>
                </div>
              ))}
            </div>
          </div>

          {/* Timeline */}
          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Case Timeline</div>
              <Users className="h-4 w-4 text-soc-text-dim" />
            </div>
            {!selectedIncident || selectedIncident.notes.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
                No notes yet. Add an analyst note to build the timeline.
              </div>
            ) : (
              <div className="space-y-2">
                {selectedIncident.notes.map((note) => (
                  <div key={note.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                    <div className="flex items-center justify-between gap-3">
                      <span className="text-xs font-semibold text-soc-text">{note.author}</span>
                      <span className="font-soc-mono text-[10px] text-soc-border-light">{formatRelativeTime(note.createdAt)}</span>
                    </div>
                    <div className="mt-1.5 text-xs leading-5 text-soc-text-dim">{note.body}</div>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* Workflow paths */}
          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Workflow Paths</div>
            <div className="space-y-1.5">
              {[
                { label: 'Alerts', action: () => onNavigate?.('alerts') },
                { label: 'Forensics', action: () => onNavigate?.('forensics') },
                { label: 'Reports', action: () => onNavigate?.('reports') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex h-9 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={item.action}
                >
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
