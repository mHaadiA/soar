import { useEffect, useState } from 'react';
import { Cloud, Shield, CheckCircle, ArrowRight, Sparkles } from 'lucide-react';
import { api } from '../../services/api';
import type { CloudResource, ShellProps } from '../../types';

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

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';
  const averageScore = resources.length ? Math.round(resources.reduce((sum, r) => sum + r.securityScore, 0) / resources.length) : 0;

  const quickActions = [
    { label: 'Open assets', detail: 'Review the linked asset inventory.', action: () => onNavigate?.('assets') },
    { label: 'Open integrations', detail: 'Inspect cloud connections.', action: () => onNavigate?.('integrations') },
    { label: 'Open settings', detail: 'Tune cloud controls.', action: () => onNavigate?.('settings') },
    { label: 'Open reports', detail: 'Generate cloud posture reports.', action: () => onNavigate?.('reports') }
  ];

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Cloud Posture</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Cloud Security</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Multi-cloud inventory, compliance posture, and risk visibility with direct links to the rest of the platform.
            </p>
          </div>
          <div className="grid gap-2 sm:grid-cols-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Resources</div>
              <div className="mt-1 text-lg font-semibold text-white">{resources.length}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Avg Score</div>
              <div className="mt-1 text-lg font-semibold text-white">{averageScore}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Compliant</div>
              <div className="mt-1 text-lg font-semibold text-white">{resources.filter((r) => r.compliance.length > 0).length}</div>
            </div>
          </div>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Cloud inventory</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Cloud Resources', value: resources.length, icon: Cloud, detail: 'Open resource inventory.' },
          { label: 'Security Score', value: averageScore, icon: Shield, detail: 'Inspect posture scoring.' },
          { label: 'Compliant', value: resources.filter((r) => r.compliance.length > 0).length, icon: CheckCircle, detail: 'Review compliant resources.' },
          { label: 'Providers', value: new Set(resources.map((r) => r.provider)).size, icon: Sparkles, detail: 'Inspect provider coverage.' }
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
                  detail: 'Open cloud posture and resource details.',
                  module: 'cloud'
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

      <div className="grid gap-6 xl:grid-cols-[1.25fr_0.75fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Cloud Resources</h3>
              <p className="mt-1 text-sm text-slate-400">Click any row to inspect resource posture and compliance context.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('settings')}
            >
              Open settings
            </button>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Name</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Type</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Provider</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Region</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Security</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-slate-400">Loading cloud resources...</td>
                  </tr>
                ) : resources.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-slate-400">No cloud resources found</td>
                  </tr>
                ) : (
                  resources.map((resource) => (
                    <tr
                      key={resource.id}
                      className="cursor-pointer border-b border-white/5 hover:bg-white/5"
                      onClick={() =>
                        onOpenDrawer?.({
                          kind: 'packet',
                          title: resource.name,
                          summary: 'Open cloud resource details.',
                          detail: `${resource.provider} • ${resource.region} • ${resource.status}`,
                          module: 'cloud'
                        })
                      }
                    >
                      <td className="px-4 py-4 font-semibold text-white">{resource.name}</td>
                      <td className="px-4 py-4 capitalize text-white">{resource.type}</td>
                      <td className="px-4 py-4 uppercase text-white">{resource.provider}</td>
                      <td className="px-4 py-4 text-white">{resource.region}</td>
                      <td className="px-4 py-4">
                        <span
                          className={`rounded-full px-3 py-1 text-xs font-medium ${
                            resource.status === 'running'
                              ? 'bg-emerald-500/10 text-emerald-300'
                              : resource.status === 'stopped'
                                ? 'bg-amber-500/10 text-amber-300'
                                : 'bg-rose-500/10 text-rose-300'
                          }`}
                        >
                          {resource.status.toUpperCase()}
                        </span>
                      </td>
                      <td className="px-4 py-4 font-semibold text-white">{resource.securityScore}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Discovery & Actions</h3>
                <p className="mt-1 text-sm text-slate-400">The next cloud work an operator typically needs.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {quickActions.map((item) => (
                <button
                  key={item.label}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={item.action}
                >
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">{item.detail}</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>

          <div className={panel}>
            <h3 className="text-xl font-semibold text-white">Staleness & Coverage</h3>
            <p className="mt-2 text-sm leading-6 text-slate-400">
              Cloud posture is only useful when telemetry is current. Missing cloud resources are shown truthfully.
            </p>
            <div className="mt-4 space-y-3">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Freshness</div>
                <div className="mt-2 text-lg font-semibold text-white">30s refresh cadence</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Coverage</div>
                <div className="mt-2 text-lg font-semibold text-white">{resources.length ? `${resources.length} resources tracked` : 'Waiting for telemetry'}</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
