import { useEffect, useState } from 'react';
import { Search, Shield, Globe, ArrowRight, Sparkles } from 'lucide-react';
import { api } from '../../services/api';
import type { ThreatIntelligence, ShellProps } from '../../types';

export default function ThreatIntel({ onOpenDrawer, onNavigate }: ShellProps) {
  const [intel, setIntel] = useState<ThreatIntelligence[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async () => {
      try {
        const data = await api.getThreatIntelligence();
        setIntel(data);
      } catch (error) {
        console.error('Error fetching threat intelligence:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
    const interval = setInterval(fetchData, 60000);
    return () => clearInterval(interval);
  }, []);

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical': return 'text-rose-300 bg-rose-500/10';
      case 'high': return 'text-amber-300 bg-amber-500/10';
      case 'medium': return 'text-yellow-300 bg-yellow-500/10';
      default: return 'text-cyan-200 bg-cyan-500/10';
    }
  };

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  const quickActions = [
    { label: 'Open assets', detail: 'Jump to asset inventory.', action: () => onNavigate?.('assets') },
    { label: 'Open integrations', detail: 'Review connected tools.', action: () => onNavigate?.('integrations') },
    { label: 'Open reports', detail: 'Generate intelligence reports.', action: () => onNavigate?.('reports') },
    { label: 'Open settings', detail: 'Tune intelligence workflows.', action: () => onNavigate?.('settings') }
  ];

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Threat Intelligence</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Threat Intelligence Platform</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Centralized IOC tracking, campaign attribution, and high-confidence indicator review.
            </p>
          </div>
          <div className="grid gap-2 sm:grid-cols-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">IOCs</div>
              <div className="mt-1 text-lg font-semibold text-white">{intel.length}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Confidence</div>
              <div className="mt-1 text-lg font-semibold text-white">{intel.filter((item) => item.confidence > 80).length}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Critical</div>
              <div className="mt-1 text-lg font-semibold text-white">{intel.filter((item) => item.severity === 'critical').length}</div>
            </div>
          </div>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">IOC corpus</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active IOCs', value: intel.length, icon: Search, detail: 'Open IOC intelligence.' },
          { label: 'High Confidence', value: intel.filter((i) => i.confidence > 80).length, icon: Shield, detail: 'Review trusted indicators.' },
          { label: 'Critical Severity', value: intel.filter((i) => i.severity === 'critical').length, icon: Globe, detail: 'Review critical campaigns.' },
          { label: 'Campaigns', value: new Set(intel.map((i) => i.campaign)).size, icon: Sparkles, detail: 'Inspect campaign clusters.' }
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
                  detail: 'Review the current IOC corpus and attribution details.',
                  module: 'threat-intel'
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
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Indicators of Compromise</h3>
              <p className="mt-1 text-sm text-slate-400">Click any IOC row to inspect its lineage and campaign context.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('reports')}
            >
              Generate report
            </button>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">IOC</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Type</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Severity</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Confidence</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Source</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Campaign</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-slate-400">Loading threat intelligence...</td>
                  </tr>
                ) : intel.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-slate-400">No threat intelligence data available</td>
                  </tr>
                ) : (
                  intel.map((item) => (
                    <tr
                      key={item.id}
                      className="cursor-pointer border-b border-white/5 hover:bg-white/5"
                      onClick={() =>
                        onOpenDrawer?.({
                          kind: 'packet',
                          title: item.ioc,
                          summary: 'Open IOC details.',
                          detail: `${item.type} • ${item.severity} • ${item.campaign}`,
                          module: 'threat-intel'
                        })
                      }
                    >
                      <td className="px-4 py-4 font-mono text-sm text-white">{item.ioc}</td>
                      <td className="px-4 py-4 text-sm capitalize text-white">{item.type}</td>
                      <td className="px-4 py-4">
                        <span className={`rounded-full px-3 py-1 text-xs font-semibold uppercase ${getSeverityColor(item.severity)}`}>
                          {item.severity}
                        </span>
                      </td>
                      <td className="px-4 py-4 text-sm text-white">{item.confidence}%</td>
                      <td className="px-4 py-4 text-sm text-slate-300">{item.source}</td>
                      <td className="px-4 py-4 text-sm text-cyan-200">{item.campaign}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Discovery & Actions</h3>
              <p className="mt-1 text-sm text-slate-400">Where intelligence should send the operator next.</p>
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
      </div>
    </div>
  );
}
