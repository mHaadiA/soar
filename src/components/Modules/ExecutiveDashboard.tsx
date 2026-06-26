import { TrendingDown, TrendingUp, FileText, Shield, Users, AlertTriangle } from 'lucide-react';
import { useEffect, useMemo, useState } from 'react';
import { api } from '../../services/api';
import type { ExecutiveMetric, ShellProps } from '../../types';

function TrendSpark({ values }: { values: number[] }) {
  const max = Math.max(...values);
  const min = Math.min(...values);
  const range = Math.max(1, max - min);
  const w = 100, h = 50;
  const pts = values.map((v, i) => {
    const x = (i / (values.length - 1)) * w;
    const y = h - ((v - min) / range) * (h - 8) - 4;
    return `${x},${y}`;
  }).join(' ');
  const area = `0,${h} ` + pts + ` ${w},${h}`;
  return (
    <svg viewBox={`0 0 ${w} ${h}`} className="h-12 w-full" preserveAspectRatio="none">
      <defs>
        <linearGradient id="execGrad" x1="0" x2="0" y1="0" y2="1">
          <stop offset="0%" stopColor="#58a6ff" stopOpacity="0.3" />
          <stop offset="100%" stopColor="#58a6ff" stopOpacity="0" />
        </linearGradient>
      </defs>
      <polygon points={area} fill="url(#execGrad)" />
      <polyline fill="none" stroke="#58a6ff" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" points={pts} />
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
    const byName = new Map(metrics.map((m) => [m.metricName, m]));
    return {
      security: metrics.find((m) => m.metricType === 'security'),
      compliance: metrics.find((m) => m.metricType === 'compliance'),
      assets: byName.get('Monitored Assets'),
      users: byName.get('Active Users')
    };
  }, [metrics]);

  const trendSeries = useMemo(() => {
    const v = metrics.slice(0, 8).map((m) => m.value);
    return v.length ? v : [62, 66, 65, 68, 70, 72, 74, 76];
  }, [metrics]);

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Executive Analytics</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Board view of security posture, compliance, operations, and capacity.</p>
        </div>
        <div className="flex items-center gap-2">
          <button
            className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-3 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
            onClick={() => onNavigate?.('reports')}
          >
            <FileText className="h-3.5 w-3.5" /> Reports
          </button>
          <button
            className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
            onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Executive brief', summary: 'Board posture snapshot.', detail: 'Open summary linked to incidents, compliance, and operations.', module: 'executive' })}
          >
            Brief
          </button>
        </div>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Security Score', icon: Shield, metric: metricMap.security, target: 'alerts' as const, accent: 'text-soc-blue' },
          { label: 'Compliance', icon: FileText, metric: metricMap.compliance, target: 'compliance' as const, accent: 'text-soc-amber' },
          { label: 'Assets', icon: AlertTriangle, metric: metricMap.assets, target: 'assets' as const, accent: 'text-soc-red' },
          { label: 'Users', icon: Users, metric: metricMap.users, target: 'users' as const, accent: 'text-emerald-400' }
        ].map((c) => {
          const Icon = c.icon;
          return (
            <button key={c.label} className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`} onClick={() => onNavigate?.(c.target)}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{c.label}</span>
                <Icon className={`h-4 w-4 ${c.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{c.metric ? formatValue(c.metric.value, c.metric.unit) : '—'}</div>
              <div className="mt-1 text-xs text-soc-text-dim">{c.metric?.metricName || 'No metric mapped'}</div>
            </button>
          );
        })}
      </div>

      {/* Trend + Action queue */}
      <div className="grid gap-4 xl:grid-cols-[1.05fr_0.95fr]">
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div>
              <div className="text-sm font-semibold text-soc-text">Posture Trend</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Recent executive metric movement</div>
            </div>
          </div>
          <div className="rounded-lg border border-soc-border bg-soc-surface px-3 py-2">
            <TrendSpark values={trendSeries} />
          </div>
          <div className="mt-3 grid gap-2 sm:grid-cols-2">
            {metrics.slice(0, 4).map((metric) => (
              <button
                key={metric.id}
                className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                onClick={() => onOpenDrawer?.({ kind: 'packet', title: metric.metricName, summary: 'Metric detail and context.', detail: `${metric.metricType} · ${formatValue(metric.value, metric.unit)}`, module: 'executive' })}
              >
                <div className="flex items-center justify-between">
                  <span className="text-xs text-soc-text-dim">{metric.metricName}</span>
                  {metric.trend === 'up'
                    ? <TrendingUp className="h-3.5 w-3.5 text-emerald-400" />
                    : metric.trend === 'down'
                      ? <TrendingDown className="h-3.5 w-3.5 text-soc-red" />
                      : <span className="h-2 w-2 rounded-full bg-soc-amber" />}
                </div>
                <div className="mt-1.5 text-base font-semibold text-soc-text">{formatValue(metric.value, metric.unit)}</div>
              </button>
            ))}
          </div>
        </div>

        <div className={`${card} p-4`}>
          <div className="mb-3">
            <div className="text-sm font-semibold text-soc-text">Action Queue</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Fast paths for board-to-operations follow-up</div>
          </div>
          <div className="space-y-2">
            {[
              { label: 'Open compliance verification', detail: 'Review framework evidence and gaps.', target: 'compliance' as const },
              { label: 'Review incident posture', detail: 'See severity and lifecycle state.', target: 'incidents' as const },
              { label: 'Validate integration health', detail: 'Confirm ingestion and sync status.', target: 'integrations' as const },
              { label: 'Open executive reports', detail: 'Export board-ready summaries.', target: 'reports' as const }
            ].map((entry) => (
              <button
                key={entry.label}
                className="flex w-full items-start gap-3 rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                onClick={() => onNavigate?.(entry.target)}
              >
                <div className="mt-0.5 h-1.5 w-1.5 shrink-0 rounded-full bg-soc-blue" />
                <div>
                  <div className="text-sm font-medium text-soc-text">{entry.label}</div>
                  <div className="mt-0.5 text-xs text-soc-text-dim">{entry.detail}</div>
                </div>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
