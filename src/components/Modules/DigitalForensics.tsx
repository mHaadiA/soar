import { Microscope, FileText, Clock, AlertTriangle, Plus, ChevronRight } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { ForensicCase, ShellProps } from '../../types';

function SeverityBadge({ severity }: { severity: string }) {
  const cls = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{severity}</span>;
}

function StatusBadge({ status }: { status: string }) {
  const cls = status === 'open'
    ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
    : status === 'investigating'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : status === 'analysis'
        ? 'border-violet-400/30 bg-violet-400/10 text-violet-400'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{status}</span>;
}

export default function DigitalForensics({ onNavigate, onOpenDrawer }: ShellProps) {
  const [cases, setCases] = useState<ForensicCase[]>([]);

  useEffect(() => {
    void api.getForensicCases().then(setCases).catch(() => setCases([]));
  }, []);

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Digital Forensics</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Investigation, evidence, and case management.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'New forensic case', summary: 'Open the evidence intake drawer.', detail: 'Prepare a new case.', module: 'forensics' })}
        >
          <Plus className="h-3.5 w-3.5" /> New Case
        </button>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Open Cases', value: cases.filter((c) => c.status !== 'closed').length, icon: Microscope, accent: 'text-soc-blue' },
          { label: 'Evidence Items', value: cases.reduce((a, c) => a + c.evidenceCount, 0), icon: FileText, accent: 'text-soc-amber' },
          { label: 'Critical Cases', value: cases.filter((c) => c.severity === 'critical').length, icon: AlertTriangle, accent: 'text-soc-red' },
          { label: 'Avg Resolution', value: 'N/A', icon: Clock, accent: 'text-emerald-400' }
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

      {/* Cases table + actions */}
      <div className="grid gap-4 xl:grid-cols-[1.2fr_0.8fr]">
        {/* Cases */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Active Cases</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click a case to open evidence and timeline context</div>
            </div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('reports')}
            >Reports</button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['Case', 'Type', 'Severity', 'Status', 'Evidence', 'Opened', ''].map((h, i) => (
                    <th key={i} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {cases.length === 0 ? (
                  <tr><td colSpan={7} className="px-4 py-6 text-sm text-soc-border-light">No forensic cases recorded yet.</td></tr>
                ) : (
                  cases.map((fc) => (
                    <tr
                      key={fc.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: fc.caseNumber, summary: 'Forensic case details.', detail: `${fc.title} · ${fc.caseType} · ${fc.status}`, module: 'forensics' })}
                    >
                      <td className="px-4 py-2">
                        <div className="font-soc-mono text-[11px] font-semibold text-soc-blue">{fc.caseNumber}</div>
                        <div className="max-w-[140px] truncate text-xs text-soc-text-dim">{fc.title}</div>
                      </td>
                      <td className="px-4 py-2">
                        <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold capitalize text-soc-text-dim">{fc.caseType.replace('_', ' ')}</span>
                      </td>
                      <td className="px-4 py-2"><SeverityBadge severity={fc.severity} /></td>
                      <td className="px-4 py-2"><StatusBadge status={fc.status} /></td>
                      <td className="px-4 py-2 text-sm text-soc-text">{fc.evidenceCount}</td>
                      <td className="px-4 py-2 font-soc-mono text-[11px] text-soc-text-dim">{new Date(fc.openedAt).toLocaleDateString()}</td>
                      <td className="px-4 py-2">
                        <button className="text-[11px] font-semibold text-soc-blue hover:underline" onClick={(e) => { e.stopPropagation(); onNavigate?.('reports'); }}>View</button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Side panel */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Investigation Focus</div>
            <div className="space-y-1.5">
              {[
                { label: 'Evidence intake', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Evidence intake', summary: 'Open evidence intake flow.', module: 'forensics' }) },
                { label: 'Open reports', action: () => onNavigate?.('reports') },
                { label: 'Open assets', action: () => onNavigate?.('assets') }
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

          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Case Timeline</div>
              <Plus className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="space-y-2">
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Queue</div>
                <div className="mt-1 text-base font-semibold text-soc-text">{cases.filter((c) => c.status !== 'closed').length} open investigations</div>
              </div>
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Freshness</div>
                <div className="mt-1 text-sm text-soc-text">Case timeline updates live</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
