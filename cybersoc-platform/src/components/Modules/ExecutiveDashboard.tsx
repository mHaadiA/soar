import { TrendingDown, TrendingUp, FileText, Shield, Users, AlertTriangle } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { api } from '../../services/api';
import type { ExecutiveMetric, ShellProps } from '../../types';

function TrendSpark({ values }: { values: number[] }) {
  const max = Math.max(...values);
  const min = Math.min(...values);
  const range = Math.max(1, max - min);
  const points = values
    .map((value, index) => {
      const x = (index / (values.length - 1)) * 100;
      const y = 100 - ((value - min) / range) * 78 - 10;
      return `${x},${y}`;
    })
    .join(' ');
  return (
    <svg viewBox="0 0 100 100" className="h-14 w-full">
      <polyline fill="none" stroke="#22d3ee" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" points={points} />
    </svg>
  );
}

function formatValue(value: number, unit?: string) {
  if (unit === 'USD') return `$${value.toLocaleString()}`;
  if (unit === '%') return `${value}%`;
  return `${value}${unit ? ` ${unit}` : ''}`;
}

export default function ExecutiveDashboard({ onOpenDrawer, onNavigate }: ShellProps) {
  const [metrics, setMetrics] = useState<ExecutiveMetric[]>([]);

  useEffect(() => {
    void api.getExecutiveMetrics().then(setMetrics).catch(() => setMetrics([]));
  }, []);

  const metricMap = useMemo(() => {
    const byName = new Map(metrics.map((item) => [item.metricName, item]));
    const security = metrics.find((item) => item.metricType === 'security');
    const compliance = metrics.find((item) => item.metricType === 'compliance');
    return {
      security,
      compliance,
      assets: byName.get('Monitored Assets'),
      users: byName.get('Active Users')
    };
  }, [metrics]);

  const trendSeries = useMemo(() => {
    const values = metrics.slice(0, 8).map((item) => item.value);
    return values.length ? values : [62, 66, 65, 68, 70, 72, 74, 76];
  }, [metrics]);

  return (
    <div className="space-y-6">
      <section className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.12),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Executive Pulse</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Executive Dashboard</h2>
            <p className="mt-3 max-w-3xl text-sm leading-6 text-slate-300">
              Concise board view of security posture, compliance coverage, operations load, and team capacity.
            </p>
          </div>
          <div className="flex flex-wrap gap-2">
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm text-white transition hover:bg-white/10" onClick={() => onNavigate?.('reports')}>
              Reports
            </button>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm text-white transition hover:bg-white/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Executive brief', summary: 'Board posture snapshot.', detail: 'Open summary linked to incidents, compliance, and operations.', module: 'executive' })}>
              Brief
            </button>
          </div>
        </div>
      </section>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Security', icon: Shield, metric: metricMap.security, target: 'alerts' as const },
          { label: 'Compliance', icon: FileText, metric: metricMap.compliance, target: 'compliance' as const },
          { label: 'Assets', icon: AlertTriangle, metric: metricMap.assets, target: 'assets' as const },
          { label: 'Users', icon: Users, metric: metricMap.users, target: 'users' as const }
        ].map((card) => {
          const Icon = card.icon;
          return (
            <button key={card.label} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.(card.target)}>
              <div className="flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.24em] text-slate-400">{card.label}</div>
                <Icon className="h-4 w-4 text-cyan-300" />
              </div>
              <div className="mt-3 text-3xl font-semibold text-white">{card.metric ? formatValue(card.metric.value, card.metric.unit) : '0'}</div>
              <div className="mt-2 text-sm text-slate-400">{card.metric?.metricName || 'No metric mapped'}</div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.05fr_0.95fr]">
        <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Posture Trend</h3>
              <p className="mt-1 text-sm text-slate-400">Recent executive metric movement.</p>
            </div>
          </div>
          <div className="rounded-[1.5rem] border border-white/10 bg-slate-950/50 p-4">
            <TrendSpark values={trendSeries} />
          </div>
          <div className="mt-4 grid gap-3 sm:grid-cols-2">
            {metrics.slice(0, 4).map((metric) => (
              <button
                key={metric.id}
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'packet', title: metric.metricName, summary: 'Metric detail and context.', detail: `${metric.metricType} • ${formatValue(metric.value, metric.unit)}`, module: 'executive' })}
              >
                <div className="flex items-center justify-between">
                  <div className="text-sm text-slate-300">{metric.metricName}</div>
                  {metric.trend === 'up' ? <TrendingUp className="h-4 w-4 text-emerald-300" /> : metric.trend === 'down' ? <TrendingDown className="h-4 w-4 text-rose-300" /> : <div className="h-2 w-2 rounded-full bg-amber-300" />}
                </div>
                <div className="mt-1 text-lg font-semibold text-white">{formatValue(metric.value, metric.unit)}</div>
              </button>
            ))}
          </div>
        </section>

        <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Action Queue</h3>
              <p className="mt-1 text-sm text-slate-400">Fast paths for board-to-operations follow-up.</p>
            </div>
          </div>
          <div className="space-y-3">
            {[
              { label: 'Open compliance verification', detail: 'Review framework evidence and gaps.', target: 'compliance' as const },
              { label: 'Review incident posture', detail: 'See severity and lifecycle state.', target: 'incidents' as const },
              { label: 'Validate integration health', detail: 'Confirm ingestion and sync status.', target: 'integrations' as const },
              { label: 'Open executive reports', detail: 'Export board-ready summaries.', target: 'reports' as const }
            ].map((entry) => (
              <button key={entry.label} className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.(entry.target)}>
                <div className="font-medium text-white">{entry.label}</div>
                <div className="mt-1 text-sm text-slate-400">{entry.detail}</div>
              </button>
            ))}
          </div>
        </section>
      </div>
    </div>
  );
}
