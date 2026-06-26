import { Target, Search, Play, CheckCircle, Plus, ChevronRight } from 'lucide-react';
import { useState, useEffect, useCallback, type FormEvent } from 'react';
import { api } from '../../services/api';
import FormModal, { Field, TextField, SelectField } from './FormModal';
import type { HuntingQuery, ShellProps, ThreatHunt } from '../../types';

function PriorityBadge({ priority }: { priority: string }) {
  const cls = priority === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : priority === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{priority}</span>;
}

export default function ThreatHunting({ onOpenDrawer, onNavigate }: ShellProps) {
  const [hunts, setHunts] = useState<ThreatHunt[]>([]);
  const [queries, setQueries] = useState<HuntingQuery[]>([]);
  const [showCreate, setShowCreate] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const emptyForm = { huntName: '', hypothesis: '', description: '', priority: 'medium' as ThreatHunt['priority'], status: 'planning' as ThreatHunt['status'] };
  const [form, setForm] = useState(emptyForm);

  const loadData = useCallback(
    () =>
      api.getThreatHunting()
        .then(({ hunts: h, queries: q }) => { setHunts(h); setQueries(q); })
        .catch(() => { setHunts([]); setQueries([]); }),
    []
  );

  useEffect(() => { void loadData(); }, [loadData]);

  const submitCreate = async (event: FormEvent) => {
    event.preventDefault();
    if (!form.huntName.trim() || !form.hypothesis.trim()) {
      setError('Hunt name and hypothesis are required.');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      await api.createThreatHunt({
        huntName: form.huntName.trim(),
        hypothesis: form.hypothesis.trim(),
        description: form.description.trim() || undefined,
        priority: form.priority,
        status: form.status,
      });
      await loadData();
      setShowCreate(false);
      setForm(emptyForm);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to create hunt.');
    } finally {
      setSubmitting(false);
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Threat Hunting</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Proactive detection, hypothesis tracking, and drill-down into hunt outputs.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => { setError(null); setForm(emptyForm); setShowCreate(true); }}
        >
          <Plus className="h-3.5 w-3.5" /> New Hunt
        </button>
      </div>

      {showCreate && (
        <FormModal
          title="New threat hunt"
          description="Stage a hunt with a hypothesis to investigate."
          submitLabel="Create hunt"
          submitting={submitting}
          error={error}
          onClose={() => setShowCreate(false)}
          onSubmit={submitCreate}
        >
          <Field label="Hunt name"><TextField value={form.huntName} onChange={(v) => setForm((f) => ({ ...f, huntName: v }))} placeholder="Lateral movement via RDP" required /></Field>
          <Field label="Hypothesis"><TextField value={form.hypothesis} onChange={(v) => setForm((f) => ({ ...f, hypothesis: v }))} placeholder="Adversary is pivoting using stolen credentials" required /></Field>
          <Field label="Description"><TextField value={form.description} onChange={(v) => setForm((f) => ({ ...f, description: v }))} placeholder="Optional scope / notes" /></Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Priority"><SelectField value={form.priority} onChange={(v) => setForm((f) => ({ ...f, priority: v as ThreatHunt['priority'] }))} options={['critical', 'high', 'medium', 'low']} /></Field>
            <Field label="Status"><SelectField value={form.status} onChange={(v) => setForm((f) => ({ ...f, status: v as ThreatHunt['status'] }))} options={['planning', 'active', 'completed', 'cancelled']} /></Field>
          </div>
        </FormModal>
      )}

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active Hunts', value: hunts.filter((h) => h.status === 'active').length, icon: Target, accent: 'text-soc-blue' },
          { label: 'Total Queries', value: queries.length, icon: Search, accent: 'text-soc-amber' },
          { label: 'Findings', value: hunts.reduce((a, h) => a + h.findingsCount, 0), icon: CheckCircle, accent: 'text-emerald-400' },
          { label: 'Executions', value: hunts.reduce((a, h) => a + h.queriesExecuted, 0), icon: Play, accent: 'text-soc-red' }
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

      {/* Hunts table + queries */}
      <div className="grid gap-4 xl:grid-cols-[1.15fr_0.85fr]">
        {/* Hunts */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Active Hunts</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click a hunt to inspect hypothesis, findings, and next steps</div>
            </div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('threat-intel')}
            >Threat Intel</button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['Hunt Name', 'Priority', 'Status', 'Findings', 'Started', ''].map((h, i) => (
                    <th key={i} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {hunts.length === 0 ? (
                  <tr><td colSpan={6} className="px-4 py-6 text-sm text-soc-border-light">No hunts recorded yet.</td></tr>
                ) : (
                  hunts.map((hunt) => (
                    <tr
                      key={hunt.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: hunt.huntName, summary: 'Hunt details.', detail: `${hunt.hypothesis} · ${hunt.status} · ${hunt.priority}`, module: 'threat-hunting' })}
                    >
                      <td className="px-4 py-2">
                        <div className="text-sm font-medium text-soc-text">{hunt.huntName}</div>
                        <div className="text-xs text-soc-text-dim">{hunt.hypothesis}</div>
                      </td>
                      <td className="px-4 py-2"><PriorityBadge priority={hunt.priority} /></td>
                      <td className="px-4 py-2">
                        <span className="rounded border border-emerald-400/30 bg-emerald-400/10 px-2 py-0.5 text-[10px] font-semibold text-emerald-400">{hunt.status}</span>
                      </td>
                      <td className="px-4 py-2 text-sm font-semibold text-soc-text">{hunt.findingsCount}</td>
                      <td className="px-4 py-2 font-soc-mono text-[11px] text-soc-text-dim">{new Date(hunt.startedAt).toLocaleDateString()}</td>
                      <td className="px-4 py-2">
                        <button
                          className="text-[11px] font-semibold text-soc-blue hover:underline"
                          onClick={(e) => { e.stopPropagation(); onNavigate?.('threat-intel'); }}
                        >View</button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Queries + actions */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Detection Queries</div>
            {queries.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">No detection queries saved yet.</div>
            ) : (
              <div className="space-y-2">
                {queries.map((query) => (
                  <div key={query.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                    <div className="mb-2 flex items-center justify-between gap-2">
                      <div>
                        <div className="text-sm font-medium text-soc-text">{query.queryName}</div>
                        <div className="mt-0.5 flex items-center gap-1.5">
                          <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-1.5 py-0.5 text-[10px] font-semibold text-soc-blue">{query.queryType.toUpperCase()}</span>
                          <span className="text-[10px] text-soc-border-light">{query.executionCount}× executed</span>
                        </div>
                      </div>
                      <button
                        className="flex h-7 items-center gap-1 rounded-lg border border-soc-border bg-soc-container px-2 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                        onClick={() => onOpenDrawer?.({ kind: 'packet', title: query.queryName, summary: 'Run hunt query and inspect results.', detail: query.queryText, module: 'threat-hunting' })}
                      >
                        <Play className="h-3 w-3" /> Run
                      </button>
                    </div>
                    <div className="rounded border border-soc-border bg-soc-base p-2 font-soc-mono text-xs text-soc-text-dim">{query.queryText}</div>
                    {(query.mitreTechniques.length > 0 || query.tags.length > 0) && (
                      <div className="mt-2 flex flex-wrap gap-1">
                        {query.mitreTechniques.map((t) => <span key={t} className="rounded border border-violet-400/20 bg-violet-400/10 px-1.5 py-0.5 text-[10px] text-violet-400">{t}</span>)}
                        {query.tags.map((t) => <span key={t} className="rounded border border-soc-border bg-soc-container px-1.5 py-0.5 text-[10px] text-soc-text-dim">{t}</span>)}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            )}
          </div>

          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Workflow Actions</div>
              <Plus className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="space-y-1.5">
              {[
                { label: 'Create hunt', action: () => { setError(null); setForm(emptyForm); setShowCreate(true); } },
                { label: 'Open reports', action: () => onNavigate?.('reports') },
                { label: 'Open settings', action: () => onNavigate?.('settings') }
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
