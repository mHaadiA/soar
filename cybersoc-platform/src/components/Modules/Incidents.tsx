import { useEffect, useMemo, useState } from 'react';
import { AlertTriangle, ArrowRight, Clock, FileText, PencilLine, Plus, Sparkles, Target, Users } from 'lucide-react';
import { api } from '../../services/api';
import type { Incident, ShellProps } from '../../types';

export default function Incidents({ onNavigate, onOpenDrawer, currentUser }: ShellProps) {
  const [incidents, setIncidents] = useState<Incident[]>([]);
  const [loading, setLoading] = useState(true);
  const [savingId, setSavingId] = useState('');
  const [statusUpdatingId, setStatusUpdatingId] = useState('');
  const [noteSavingId, setNoteSavingId] = useState('');
  const [selectedIncidentId, setSelectedIncidentId] = useState('');
  const [draft, setDraft] = useState({
    title: '',
    description: '',
    severity: 'medium' as Incident['severity'],
    status: 'open' as Incident['status'],
    owner: '',
    assignedTo: '',
    dueAt: '',
    resolutionSummary: '',
    tags: '',
    note: ''
  });

  const fetchData = async () => {
    setLoading(true);
    try {
      const data = await api.getIncidents();
      setIncidents(data);
      setSelectedIncidentId((current) => {
        if (current && data.some((incident) => incident.id === current)) {
          return current;
        }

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

  useEffect(() => {
    void fetchData();
  }, []);

  const panel =
    'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  const counts = useMemo(
    () => ({
      open: incidents.filter((incident) => incident.status === 'open').length,
      investigating: incidents.filter((incident) => incident.status === 'investigating').length,
      contained: incidents.filter((incident) => incident.status === 'contained').length,
      resolved: incidents.filter((incident) => incident.status === 'resolved').length
    }),
    [incidents]
  );

  const selectedIncident = incidents.find((incident) => incident.id === selectedIncidentId) ?? incidents[0] ?? null;

  useEffect(() => {
    if (!selectedIncident) {
      return;
    }

    setDraft({
      title: selectedIncident.title,
      description: selectedIncident.description,
      severity: selectedIncident.severity,
      status: selectedIncident.status,
      owner: selectedIncident.owner || '',
      assignedTo: selectedIncident.assignedTo || '',
      dueAt: selectedIncident.dueAt ? selectedIncident.dueAt.toISOString().slice(0, 16) : '',
      resolutionSummary: selectedIncident.resolutionSummary || '',
      tags: selectedIncident.tags.join(', '),
      note: ''
    });
  }, [selectedIncident]);

  const getSeverityTone = (severity: Incident['severity']) => {
    switch (severity) {
      case 'critical':
        return 'border-rose-400/20 bg-rose-400/10 text-rose-200';
      case 'high':
        return 'border-amber-400/20 bg-amber-400/10 text-amber-200';
      case 'medium':
        return 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200';
      case 'low':
        return 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
    }
  };

  const getStatusTone = (status: Incident['status']) => {
    switch (status) {
      case 'open':
        return 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200';
      case 'investigating':
        return 'border-amber-400/20 bg-amber-400/10 text-amber-200';
      case 'contained':
        return 'border-violet-400/20 bg-violet-400/10 text-violet-200';
      case 'resolved':
        return 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
    }
  };

  const getLastActivity = (incident: Incident) => {
    const timestamps = [
      incident.createdAt.getTime(),
      incident.updatedAt.getTime(),
      ...incident.notes.map((note) => note.createdAt.getTime()),
      ...incident.statusHistory.map((event) => event.timestamp.getTime())
    ];

    return new Date(Math.max(...timestamps));
  };

  const formatRelativeTime = (date: Date) => {
    const deltaMinutes = Math.floor((Date.now() - date.getTime()) / 60000);
    if (deltaMinutes < 1) return 'just now';
    if (deltaMinutes < 60) return `${deltaMinutes}m ago`;
    const hours = Math.floor(deltaMinutes / 60);
    if (hours < 24) return `${hours}h ago`;
    const days = Math.floor(hours / 24);
    return `${days}d ago`;
  };

  const formatSla = (incident: Incident) => {
    if (!incident.dueAt) {
      return 'No SLA set';
    }

    const deltaHours = Math.round((incident.dueAt.getTime() - Date.now()) / (60 * 60 * 1000));
    if (deltaHours < 0) {
      return `Overdue by ${Math.abs(deltaHours)}h`;
    }
    if (deltaHours < 24) {
      return `Due in ${deltaHours}h`;
    }
    return `Due in ${Math.round(deltaHours / 24)}d`;
  };

  const getSlaTone = (incident: Incident) => {
    if (!incident.dueAt) {
      return 'border-white/10 bg-white/5 text-slate-300';
    }

    const deltaHours = (incident.dueAt.getTime() - Date.now()) / (60 * 60 * 1000);
    if (deltaHours < 0) {
      return 'border-rose-400/20 bg-rose-400/10 text-rose-200';
    }
    if (deltaHours < 24) {
      return 'border-amber-400/20 bg-amber-400/10 text-amber-200';
    }
    return 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
  };

  const openIncidentDrawer = (incident: Incident) => {
    onOpenDrawer?.({
      kind: 'packet',
      title: incident.incidentNumber,
      summary: 'Inspect persisted incident details and context.',
      detail: `${incident.title} • ${incident.severity} • ${incident.status}`,
      module: 'incidents',
      context: {
        incident_id: incident.id,
        incident_number: incident.incidentNumber,
        title: incident.title,
        description: incident.description,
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
        created_at: incident.createdAt.toISOString(),
        updated_at: incident.updatedAt.toISOString(),
        closed_at: incident.closedAt ? incident.closedAt.toISOString() : '',
        context: incident.context
      }
    });
  };

  const handleStatusChange = async (incident: Incident, status: Incident['status']) => {
    setStatusUpdatingId(incident.id);
    try {
      const updated = await api.updateIncidentStatus(incident.id, status);
      setIncidents((current) => current.map((item) => (item.id === updated.id ? updated : item)));
      setSelectedIncidentId(updated.id);
    } catch (error) {
      console.error('Failed to update incident status:', error);
    } finally {
      setStatusUpdatingId('');
    }
  };

  const handleSave = async () => {
    if (!selectedIncident) {
      return;
    }

    setSavingId(selectedIncident.id);
    try {
      const updated = await api.updateIncident(selectedIncident.id, {
        title: draft.title.trim(),
        description: draft.description.trim(),
        severity: draft.severity,
        status: draft.status,
        owner: draft.owner.trim() || undefined,
        assignedTo: draft.assignedTo.trim() || undefined,
        dueAt: draft.dueAt ? new Date(draft.dueAt) : null,
        resolutionSummary: draft.resolutionSummary.trim() || undefined,
        tags: draft.tags
          .split(/[\n,]/)
          .map((tag) => tag.trim())
          .filter(Boolean),
        context: selectedIncident.context
      });

      setIncidents((current) => current.map((item) => (item.id === updated.id ? updated : item)));
      setSelectedIncidentId(updated.id);
    } catch (error) {
      console.error('Failed to save incident:', error);
    } finally {
      setSavingId('');
    }
  };

  const handleAddNote = async () => {
    if (!selectedIncident || !draft.note.trim()) {
      return;
    }

    setNoteSavingId(selectedIncident.id);
    try {
      const updated = await api.addIncidentNote(selectedIncident.id, {
        body: draft.note.trim(),
        author: currentUser?.name || currentUser?.email || 'SOC'
      });

      setIncidents((current) => current.map((item) => (item.id === updated.id ? updated : item)));
      setSelectedIncidentId(updated.id);
      setDraft((current) => ({ ...current, note: '' }));
    } catch (error) {
      console.error('Failed to add incident note:', error);
    } finally {
      setNoteSavingId('');
    }
  };

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Incident Command</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Incidents</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Persisted security incidents created from alerts, threat events, or manual analyst workflow.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Create incident',
                summary: 'Open the incident response drawer.',
                detail: 'Use an alert, event, or manual workflow to stage a new incident.',
                module: 'incidents'
              })
            }
          >
            Create Incident
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Persisted</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Alert-linked</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Workflow ready</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total incidents', value: incidents.length, icon: FileText, detail: 'Open persisted records.' },
          { label: 'Open', value: counts.open, icon: AlertTriangle, detail: 'New incidents awaiting triage.' },
          { label: 'Investigating', value: counts.investigating, icon: Target, detail: 'Active analyst workstreams.' },
          { label: 'Resolved', value: counts.resolved, icon: Sparkles, detail: 'Closed or resolved incidents.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: stat.label,
                  summary: stat.detail,
                  detail: 'Open incident posture details.',
                  module: 'incidents'
                })
              }
            >
              <Icon className="mb-4 h-8 w-8 text-cyan-300" />
              <div className="text-sm text-slate-400">{stat.label}</div>
              <div className="text-3xl font-bold text-white">{stat.value}</div>
              <div className="mt-3 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-slate-400">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.2fr_0.8fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between gap-3">
            <div>
              <h3 className="text-xl font-semibold text-white">Incident Register</h3>
              <p className="mt-1 text-sm text-slate-400">Click an incident to inspect its context and lifecycle.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('alerts')}
            >
              Open alerts
            </button>
          </div>

          {loading ? (
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-8 text-center text-slate-400">Loading incidents...</div>
          ) : incidents.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 p-8 text-center text-slate-400">
              No incidents have been persisted yet. Create one from Alerts, an event drawer, or this module.
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full">
                <thead>
                  <tr className="border-b border-white/10">
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Incident</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Severity</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Owner</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Created</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                    <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Activity</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-white/5">
                  {incidents.map((incident) => {
                    const isSelected = incident.id === selectedIncidentId;

                    return (
                      <tr
                        key={incident.id}
                        className={`cursor-pointer transition hover:bg-white/5 ${isSelected ? 'bg-cyan-400/5' : ''}`}
                        onClick={() => {
                          setSelectedIncidentId(incident.id);
                          openIncidentDrawer(incident);
                        }}
                      >
                        <td className="px-4 py-4">
                          <div className="font-medium text-white">{incident.incidentNumber}</div>
                          <div className="text-sm text-slate-400">{incident.title}</div>
                        </td>
                        <td className="px-4 py-4">
                          <span className={`rounded-full border px-3 py-1 text-xs font-medium uppercase tracking-[0.18em] ${getSeverityTone(incident.severity)}`}>{incident.severity}</span>
                        </td>
                        <td className="px-4 py-4">
                          <span className={`rounded-full border px-3 py-1 text-xs font-medium uppercase tracking-[0.18em] ${getStatusTone(incident.status)}`}>{incident.status}</span>
                        </td>
                        <td className="px-4 py-4 text-sm text-white">{incident.owner || 'Unassigned'}</td>
                        <td className="px-4 py-4 text-sm text-slate-400">{incident.createdAt.toLocaleString()}</td>
                        <td className="px-4 py-4">
                          <div className="flex flex-wrap gap-2">
                            <button
                              className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10"
                              onClick={(event) => {
                                event.stopPropagation();
                                setSelectedIncidentId(incident.id);
                                openIncidentDrawer(incident);
                              }}
                            >
                              Open
                            </button>
                            <button
                              className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-cyan-100 transition hover:bg-cyan-400/15"
                              onClick={(event) => {
                                event.stopPropagation();
                                setSelectedIncidentId(incident.id);
                              }}
                            >
                              Edit
                            </button>
                            {incident.status !== 'investigating' && (
                              <button
                                className="rounded-full border border-amber-400/20 bg-amber-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-amber-100 transition hover:bg-amber-400/15 disabled:opacity-60"
                                disabled={statusUpdatingId === incident.id}
                                onClick={(event) => {
                                  event.stopPropagation();
                                  void handleStatusChange(incident, 'investigating');
                                }}
                              >
                                Investigate
                              </button>
                            )}
                            {incident.status !== 'contained' && (
                              <button
                                className="rounded-full border border-violet-400/20 bg-violet-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-violet-100 transition hover:bg-violet-400/15 disabled:opacity-60"
                                disabled={statusUpdatingId === incident.id}
                                onClick={(event) => {
                                  event.stopPropagation();
                                  void handleStatusChange(incident, 'contained');
                                }}
                              >
                                Contain
                              </button>
                            )}
                            {incident.status !== 'resolved' && (
                              <button
                                className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-emerald-100 transition hover:bg-emerald-400/15 disabled:opacity-60"
                                disabled={statusUpdatingId === incident.id}
                                onClick={(event) => {
                                  event.stopPropagation();
                                  void handleStatusChange(incident, 'resolved');
                                }}
                              >
                                Resolve
                              </button>
                            )}
                          </div>
                        </td>
                        <td className="px-4 py-4">
                          <div className="flex flex-col gap-2">
                            <span className={`inline-flex w-fit rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${getSlaTone(incident)}`}>
                              {formatSla(incident)}
                            </span>
                            <span className="text-xs uppercase tracking-[0.18em] text-slate-500">
                              Last activity {formatRelativeTime(getLastActivity(incident))}
                            </span>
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

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Incident Detail</h3>
                <p className="mt-1 text-sm text-slate-400">Selected incident with assignment, notes, and closure fields.</p>
              </div>
              <PencilLine className="h-5 w-5 text-cyan-300" />
            </div>

            {!selectedIncident ? (
              <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 p-6 text-sm text-slate-400">
                Select an incident to edit its lifecycle details.
              </div>
            ) : (
              <div className="space-y-5">
                <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-xs uppercase tracking-[0.24em] text-slate-500">{selectedIncident.incidentNumber}</div>
                  <div className="mt-2 text-2xl font-semibold text-white">{selectedIncident.title}</div>
                  <div className="mt-2 text-sm leading-6 text-slate-300">{selectedIncident.description}</div>
                  <div className="mt-4 flex flex-wrap gap-2">
                    <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${getSeverityTone(selectedIncident.severity)}`}>{selectedIncident.severity}</span>
                    <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${getStatusTone(selectedIncident.status)}`}>{selectedIncident.status}</span>
                    <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
                      Notes {selectedIncident.notes.length}
                    </span>
                    <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${getSlaTone(selectedIncident)}`}>{formatSla(selectedIncident)}</span>
                    <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
                      Last activity {formatRelativeTime(getLastActivity(selectedIncident))}
                    </span>
                  </div>
                </div>

                <div className="rounded-3xl border border-white/10 bg-slate-950/30 p-4">
                  <div className="text-sm uppercase tracking-[0.24em] text-slate-400">Case facts</div>
                  <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
                    <label className="space-y-2">
                      <span className="text-xs uppercase tracking-[0.2em] text-slate-500">Owner</span>
                      <input
                        className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                        value={draft.owner}
                        onChange={(event) => setDraft((current) => ({ ...current, owner: event.target.value }))}
                      />
                    </label>
                    <label className="space-y-2">
                      <span className="text-xs uppercase tracking-[0.2em] text-slate-500">Assigned to</span>
                      <input
                        className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                        value={draft.assignedTo}
                        onChange={(event) => setDraft((current) => ({ ...current, assignedTo: event.target.value }))}
                      />
                    </label>
                    <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                      <div className="text-xs uppercase tracking-[0.22em] text-slate-500">Last activity</div>
                      <div className="mt-2 text-sm text-white">{selectedIncident ? getLastActivity(selectedIncident).toLocaleString() : 'N/A'}</div>
                    </div>
                    <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                      <div className="text-xs uppercase tracking-[0.22em] text-slate-500">SLA</div>
                      <div className="mt-2 text-sm text-white">{selectedIncident ? formatSla(selectedIncident) : 'N/A'}</div>
                    </div>
                  </div>
                </div>

                <div className="grid gap-3 sm:grid-cols-2">
                  <label className="space-y-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Severity</span>
                    <select
                      className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.severity}
                      onChange={(event) =>
                        setDraft((current) => ({
                          ...current,
                          severity: event.target.value as Incident['severity']
                        }))
                      }
                    >
                      {['critical', 'high', 'medium', 'low'].map((severity) => (
                        <option key={severity} value={severity}>
                          {severity}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="space-y-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Status</span>
                    <select
                      className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.status}
                      onChange={(event) =>
                        setDraft((current) => ({
                          ...current,
                          status: event.target.value as Incident['status']
                        }))
                      }
                    >
                      {['open', 'investigating', 'contained', 'resolved'].map((status) => (
                        <option key={status} value={status}>
                          {status}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="space-y-2 sm:col-span-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Tags</span>
                    <input
                      className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.tags}
                      onChange={(event) => setDraft((current) => ({ ...current, tags: event.target.value }))}
                      placeholder="syslog, sangfor, vpn"
                    />
                  </label>
                  <label className="space-y-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Due date</span>
                    <input
                      type="datetime-local"
                      className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.dueAt}
                      onChange={(event) => setDraft((current) => ({ ...current, dueAt: event.target.value }))}
                    />
                  </label>
                  <label className="space-y-2 sm:col-span-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Resolution summary</span>
                    <textarea
                      className="min-h-24 w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.resolutionSummary}
                      onChange={(event) => setDraft((current) => ({ ...current, resolutionSummary: event.target.value }))}
                      placeholder="Summarize containment, remediation, and closure details."
                    />
                  </label>
                  <label className="space-y-2 sm:col-span-2">
                    <span className="text-xs uppercase tracking-[0.2em] text-slate-400">Incident notes</span>
                    <textarea
                      className="min-h-28 w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                      value={draft.note}
                      onChange={(event) => setDraft((current) => ({ ...current, note: event.target.value }))}
                      placeholder="Add an analyst note to the case timeline."
                    />
                  </label>
                </div>

                <div className="flex flex-wrap gap-3">
                  <button
                    className="inline-flex items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 text-sm font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
                    disabled={savingId === selectedIncident.id}
                    onClick={() => void handleSave()}
                  >
                    <PencilLine className="h-4 w-4" />
                    {savingId === selectedIncident.id ? 'Saving...' : 'Save case'}
                  </button>
                  <button
                    className="inline-flex items-center justify-center gap-2 rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10 disabled:cursor-not-allowed disabled:opacity-60"
                    disabled={noteSavingId === selectedIncident.id || !draft.note.trim()}
                    onClick={() => void handleAddNote()}
                  >
                    <Plus className="h-4 w-4 text-cyan-300" />
                    {noteSavingId === selectedIncident.id ? 'Adding note...' : 'Add note'}
                  </button>
                  <button
                    className="inline-flex items-center justify-center gap-2 rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10"
                    onClick={() => openIncidentDrawer(selectedIncident)}
                  >
                    <FileText className="h-4 w-4 text-slate-300" />
                    Open drawer
                  </button>
                </div>
              </div>
            )}
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Lifecycle</h3>
                <p className="mt-1 text-sm text-slate-400">Persisted incident workflow states.</p>
              </div>
              <Clock className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-500">Open</div>
                <div className="mt-2 text-2xl font-semibold text-white">{counts.open}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-500">Investigating</div>
                <div className="mt-2 text-2xl font-semibold text-white">{counts.investigating}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-500">Contained</div>
                <div className="mt-2 text-2xl font-semibold text-white">{counts.contained}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-500">Resolved</div>
                <div className="mt-2 text-2xl font-semibold text-white">{counts.resolved}</div>
              </div>
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Timeline</h3>
                <p className="mt-1 text-sm text-slate-400">Latest notes and closure context for the selected case.</p>
              </div>
              <Users className="h-5 w-5 text-cyan-300" />
            </div>
            {!selectedIncident || selectedIncident.notes.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 p-6 text-sm text-slate-400">
                No notes yet. Add the first analyst note to build the case timeline.
              </div>
            ) : (
              <div className="space-y-3">
                {selectedIncident.notes.map((note) => (
                  <div key={note.id} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                    <div className="flex items-center justify-between gap-3">
                      <div className="text-sm font-medium text-white">{note.author}</div>
                      <div className="text-xs uppercase tracking-[0.18em] text-slate-500">{note.createdAt.toLocaleString()}</div>
                    </div>
                    <div className="mt-2 text-sm leading-6 text-slate-300">{note.body}</div>
                  </div>
                ))}
              </div>
            )}
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Workflow Paths</h3>
                <p className="mt-1 text-sm text-slate-400">Jump to adjacent modules when an incident needs more context.</p>
              </div>
              <Users className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Alerts', action: () => onNavigate?.('alerts') },
                { label: 'Forensics', action: () => onNavigate?.('forensics') },
                { label: 'Reports', action: () => onNavigate?.('reports') },
                { label: 'Integrations', action: () => onNavigate?.('integrations') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={item.action}
                >
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">Open module</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
