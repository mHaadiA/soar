import { Microscope, FileText, Clock, AlertTriangle, Plus, ArrowRight, Sparkles } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { ForensicCase, ShellProps } from '../../types';

export default function DigitalForensics({ onNavigate, onOpenDrawer }: ShellProps) {
  const [cases, setCases] = useState<ForensicCase[]>([]);

  useEffect(() => {
    void api.getForensicCases()
      .then(setCases)
      .catch(() => setCases([]));
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical':
        return 'bg-rose-500/10 text-rose-300';
      case 'high':
        return 'bg-amber-500/10 text-amber-300';
      case 'medium':
        return 'bg-yellow-500/10 text-yellow-300';
      case 'low':
        return 'bg-cyan-500/10 text-cyan-200';
      default:
        return 'bg-white/5 text-slate-300';
    }
  };

  const getStatusColor = (status: string) => {
    switch (status) {
      case 'open':
        return 'bg-cyan-500/10 text-cyan-200';
      case 'investigating':
        return 'bg-amber-500/10 text-amber-300';
      case 'analysis':
        return 'bg-violet-500/10 text-violet-200';
      case 'closed':
        return 'bg-emerald-500/10 text-emerald-300';
      default:
        return 'bg-white/5 text-slate-300';
    }
  };

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Evidence Room</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Digital Forensics</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Investigation, evidence, and case management in a premium operational shell.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'New forensic case', summary: 'Open the evidence intake drawer.', detail: 'Prepare a new case without pretending it has persisted.', module: 'forensics' })}
          >
            New Case
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Evidence chain</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Open Cases', value: cases.filter((c) => c.status !== 'closed').length, icon: Microscope, detail: 'Open active investigations.' },
          { label: 'Evidence Items', value: cases.reduce((acc, c) => acc + c.evidenceCount, 0), icon: FileText, detail: 'Inspect evidence inventory.' },
          { label: 'Critical Cases', value: cases.filter((c) => c.severity === 'critical').length, icon: AlertTriangle, detail: 'Review critical investigations.' },
          { label: 'Avg Resolution', value: 'N/A', icon: Clock, detail: 'Review case resolution metrics.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button key={idx} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: stat.detail, detail: 'Open investigation details.', module: 'forensics' })}>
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
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Active Cases</h3>
              <p className="mt-1 text-sm text-slate-400">Click a case to open evidence and timeline context.</p>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('reports')}>
              Open reports
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Case</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Type</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Severity</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Evidence</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Opened</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {cases.length ? cases.map((forensicCase) => (
                  <tr key={forensicCase.id} className="cursor-pointer hover:bg-white/5" onClick={() => onOpenDrawer?.({ kind: 'packet', title: forensicCase.caseNumber, summary: 'Open forensic case details.', detail: `${forensicCase.title} • ${forensicCase.caseType} • ${forensicCase.status}`, module: 'forensics' })}>
                    <td className="px-4 py-4">
                      <div className="font-medium text-white">{forensicCase.caseNumber}</div>
                      <div className="text-sm text-slate-400">{forensicCase.title}</div>
                    </td>
                    <td className="px-4 py-4">
                      <span className="rounded-full bg-white/5 px-3 py-1 text-xs font-medium text-slate-300">{forensicCase.caseType.replace('_', ' ')}</span>
                    </td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${getSeverityColor(forensicCase.severity)}`}>{forensicCase.severity}</span>
                    </td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${getStatusColor(forensicCase.status)}`}>{forensicCase.status}</span>
                    </td>
                    <td className="px-4 py-4 text-sm text-white">{forensicCase.evidenceCount} items</td>
                    <td className="px-4 py-4 text-sm text-slate-400">{new Date(forensicCase.openedAt).toLocaleDateString()}</td>
                    <td className="px-4 py-4">
                      <button className="text-sm font-medium text-cyan-300 hover:text-cyan-200" onClick={(event) => { event.stopPropagation(); onNavigate?.('reports'); }}>
                        View
                      </button>
                    </td>
                  </tr>
                )) : (
                  <tr>
                    <td colSpan={7} className="px-4 py-6 text-sm text-slate-400">No forensic cases recorded yet.</td>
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
                <h3 className="text-xl font-semibold text-white">Investigation Focus</h3>
                <p className="mt-1 text-sm text-slate-400">Current case intake and evidence work.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Evidence intake', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Evidence intake', summary: 'Open evidence intake flow.', module: 'forensics' }) },
                { label: 'Open reports', action: () => onNavigate?.('reports') },
                { label: 'Open assets', action: () => onNavigate?.('assets') }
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

          <div className={panel}>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Case Timeline</h3>
                <p className="mt-1 text-sm text-slate-400">Truthful freshness and resolution cues.</p>
              </div>
              <Plus className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="mt-4 space-y-3">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Freshness</div>
                <div className="mt-2 text-lg font-semibold text-white">Case timeline updates live</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Queue</div>
                <div className="mt-2 text-lg font-semibold text-white">{cases.filter((caseItem) => caseItem.status !== 'closed').length} open investigations</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
