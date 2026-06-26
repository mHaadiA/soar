import { Target, Search, Play, CheckCircle, Plus, ArrowRight, Sparkles } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { HuntingQuery, ShellProps, ThreatHunt } from '../../types';

export default function ThreatHunting({ onOpenDrawer, onNavigate }: ShellProps) {
  const [hunts, setHunts] = useState<ThreatHunt[]>([]);
  const [queries, setQueries] = useState<HuntingQuery[]>([]);

  useEffect(() => {
    void api.getThreatHunting()
      .then(({ hunts: loadedHunts, queries: loadedQueries }) => {
        setHunts(loadedHunts);
        setQueries(loadedQueries);
      })
      .catch(() => {
        setHunts([]);
        setQueries([]);
      });
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Hunt Console</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Threat Hunting</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Proactive detection, hypothesis tracking, and rapid drill-down into hunt outputs.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Create hunt',
                summary: 'Open the hunt authoring flow.',
                detail: 'Use the drawer to stage a new hunt before moving to a dedicated workflow.',
                module: 'threat-hunting'
              })
            }
          >
            New Hunt
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Hypothesis-driven</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active Hunts', value: hunts.filter((h) => h.status === 'active').length, icon: Target, detail: 'Open active hunts.' },
          { label: 'Total Queries', value: queries.length, icon: Search, detail: 'Review hunt queries.' },
          { label: 'Findings', value: hunts.reduce((acc, h) => acc + h.findingsCount, 0), icon: CheckCircle, detail: 'Inspect findings.' },
          { label: 'Executions', value: hunts.reduce((acc, h) => acc + h.queriesExecuted, 0), icon: Play, detail: 'View run history.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button key={idx} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: stat.detail, detail: 'Open hunt telemetry.', module: 'threat-hunting' })}>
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

      <div className="grid gap-6 xl:grid-cols-[1.15fr_0.85fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Active Hunts</h3>
              <p className="mt-1 text-sm text-slate-400">Click a hunt to inspect hypothesis, findings, and next steps.</p>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('threat-intel')}>
              Open threat intel
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Hunt Name</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Priority</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Findings</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Started</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {hunts.length ? hunts.map((hunt) => (
                  <tr key={hunt.id} className="cursor-pointer hover:bg-white/5" onClick={() => onOpenDrawer?.({ kind: 'packet', title: hunt.huntName, summary: 'Open hunt details.', detail: `${hunt.hypothesis} • ${hunt.status} • ${hunt.priority}`, module: 'threat-hunting' })}>
                    <td className="px-4 py-4">
                      <div className="font-medium text-white">{hunt.huntName}</div>
                      <div className="text-sm text-slate-400">{hunt.hypothesis}</div>
                    </td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${hunt.priority === 'critical' ? 'bg-rose-500/10 text-rose-300' : hunt.priority === 'high' ? 'bg-amber-500/10 text-amber-300' : 'bg-cyan-500/10 text-cyan-200'}`}>
                        {hunt.priority}
                      </span>
                    </td>
                    <td className="px-4 py-4">
                      <span className="rounded-full bg-emerald-500/10 px-3 py-1 text-xs font-medium text-emerald-300">{hunt.status}</span>
                    </td>
                    <td className="px-4 py-4 text-sm text-white">{hunt.findingsCount}</td>
                    <td className="px-4 py-4 text-sm text-slate-400">{new Date(hunt.startedAt).toLocaleDateString()}</td>
                    <td className="px-4 py-4">
                      <button
                        className="text-sm font-medium text-cyan-300 hover:text-cyan-200"
                        onClick={(event) => {
                          event.stopPropagation();
                          onNavigate?.('threat-intel');
                        }}
                      >
                        View
                      </button>
                    </td>
                  </tr>
                )) : (
                  <tr>
                    <td colSpan={6} className="px-4 py-6 text-sm text-slate-400">No hunts recorded yet.</td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Detection Queries</h3>
                <p className="mt-1 text-sm text-slate-400">Reusable hunt logic with quick run actions.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {queries.map((query) => (
                <div key={query.id} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="mb-3 flex items-start justify-between gap-4">
                    <div>
                      <h4 className="text-white font-medium">{query.queryName}</h4>
                      <div className="mt-2 flex items-center gap-2">
                        <span className="rounded-full bg-cyan-400/10 px-2 py-1 text-xs font-medium text-cyan-200">{query.queryType.toUpperCase()}</span>
                        <span className="text-xs text-slate-400">Executed {query.executionCount} times</span>
                      </div>
                    </div>
                    <button className="rounded-xl border border-white/10 bg-white/5 px-3 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: query.queryName, summary: 'Run the hunt query and inspect results.', detail: query.queryText, module: 'threat-hunting' })}>
                      Run
                    </button>
                  </div>
                  <div className="rounded-xl border border-white/10 bg-white/[0.03] p-3 font-mono text-sm text-slate-300">{query.queryText}</div>
                  <div className="mt-3 flex flex-wrap gap-2">
                    {query.mitreTechniques.map((tech) => <span key={tech} className="rounded-full bg-violet-500/10 px-2 py-1 text-xs text-violet-200">{tech}</span>)}
                    {query.tags.map((tag) => <span key={tag} className="rounded-full bg-white/5 px-2 py-1 text-xs text-slate-300">{tag}</span>)}
                  </div>
                </div>
              ))}
              {!queries.length ? <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No detection queries saved yet.</div> : null}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Workflow Actions</h3>
                <p className="mt-1 text-sm text-slate-400">Hunt-next actions for the operator.</p>
              </div>
              <Plus className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Create hunt', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Create hunt', summary: 'Open the hunt authoring flow.', module: 'threat-hunting' }) },
                { label: 'Open reports', action: () => onNavigate?.('reports') },
                { label: 'Open settings', action: () => onNavigate?.('settings') }
              ].map((item) => (
                <button key={item.label} className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={item.action}>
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
