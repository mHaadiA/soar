import { useEffect, useState } from 'react';
import { Cloud, Shield, CheckCircle, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import type { CloudResource, ShellProps } from '../../types';

function statusBadge(status: string) {
  const cls = status === 'running'
    ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400'
    : status === 'stopped'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : 'border-soc-red/30 bg-soc-red/10 text-soc-red';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{status}</span>;
}

export default function CloudSecurity({ onOpenDrawer, onNavigate }: ShellProps) {
  const [resources, setResources] = useState<CloudResource[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async () => {
      try {
        const data = await api.getCloudResources();
        setResources(data);
      } catch (error) {
        console.error('Error fetching cloud resources:', error);
      } finally {
        setLoading(false);
      }
    };
    fetchData();
    const interval = setInterval(fetchData, 30000);
    return () => clearInterval(interval);
  }, []);

  const averageScore = resources.length ? Math.round(resources.reduce((s, r) => s + r.securityScore, 0) / resources.length) : 0;
  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Cloud Security</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Multi-cloud inventory, compliance posture, and risk visibility.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-3 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
          onClick={() => onNavigate?.('settings')}
        >Settings</button>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Cloud Resources', value: resources.length, icon: Cloud, accent: 'text-soc-blue' },
          { label: 'Security Score', value: averageScore, icon: Shield, accent: 'text-emerald-400' },
          { label: 'Compliant', value: resources.filter((r) => r.compliance.length > 0).length, icon: CheckCircle, accent: 'text-soc-amber' },
          { label: 'Providers', value: new Set(resources.map((r) => r.provider)).size, icon: Cloud, accent: 'text-soc-text-dim' }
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

      {/* Resources table + actions */}
      <div className="grid gap-4 xl:grid-cols-[1.25fr_0.75fr]">
        {/* Resources */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Cloud Resources</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click any row to inspect resource posture</div>
            </div>
            <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim">{resources.length} resources</span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['Name', 'Type', 'Provider', 'Region', 'Status', 'Security'].map((h) => (
                    <th key={h} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr><td colSpan={6} className="px-4 py-8 text-center text-sm text-soc-border-light">Loading cloud resources…</td></tr>
                ) : resources.length === 0 ? (
                  <tr><td colSpan={6} className="px-4 py-8 text-center text-sm text-soc-border-light">No cloud resources found.</td></tr>
                ) : (
                  resources.map((r) => (
                    <tr key={r.id} className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: r.name, summary: 'Cloud resource details.', detail: `${r.provider} · ${r.region} · ${r.status}`, module: 'cloud' })}>
                      <td className="px-4 py-2 text-sm font-semibold text-soc-text">{r.name}</td>
                      <td className="px-4 py-2 text-sm capitalize text-soc-text-dim">{r.type}</td>
                      <td className="px-4 py-2 text-xs font-semibold uppercase text-soc-blue">{r.provider}</td>
                      <td className="px-4 py-2 text-sm text-soc-text-dim">{r.region}</td>
                      <td className="px-4 py-2">{statusBadge(r.status)}</td>
                      <td className="px-4 py-2">
                        <div className="flex items-center gap-1.5">
                          <div className="h-1.5 w-12 overflow-hidden rounded-full bg-soc-border/40">
                            <div className={`h-full rounded-full ${r.securityScore >= 80 ? 'bg-emerald-400' : r.securityScore >= 50 ? 'bg-soc-amber' : 'bg-soc-red'}`} style={{ width: `${r.securityScore}%` }} />
                          </div>
                          <span className="text-xs font-semibold text-soc-text">{r.securityScore}</span>
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Actions + staleness */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Discovery & Actions</div>
            <div className="space-y-1.5">
              {[
                { label: 'Open assets', detail: 'Review linked inventory.', action: () => onNavigate?.('assets') },
                { label: 'Open integrations', detail: 'Inspect cloud connections.', action: () => onNavigate?.('integrations') },
                { label: 'Open settings', detail: 'Tune cloud controls.', action: () => onNavigate?.('settings') },
                { label: 'Open reports', detail: 'Generate posture reports.', action: () => onNavigate?.('reports') }
              ].map((item) => (
                <button key={item.label} className="flex h-10 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={item.action}>
                  <div>
                    <div className="text-xs font-medium text-soc-text">{item.label}</div>
                    <div className="text-[10px] text-soc-text-dim">{item.detail}</div>
                  </div>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>

          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Coverage</div>
            <div className="space-y-2">
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Freshness</div>
                <div className="mt-1 text-sm text-soc-text">30s refresh cadence</div>
              </div>
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Tracked</div>
                <div className="mt-1 text-sm text-soc-text">{resources.length ? `${resources.length} resources` : 'Waiting for telemetry'}</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
