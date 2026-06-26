import {
  ArrowDownRight,
  ArrowUpRight,
  CalendarRange,
  Download,
  Globe,
  Radar,
  ShieldAlert,
  TimerReset,
  TriangleAlert,
} from 'lucide-react';
import type { CSSProperties } from 'react';
import type { ShellProps } from '../../../types';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type TrendDirection = 'up' | 'down';

interface MetricCardDef {
  label: string;
  value: string;
  delta: string;
  direction: TrendDirection;
  icon: typeof Radar;
  bars: number[];
}

interface SeverityDay {
  day: string;
  totalHeight: number;
  critical: number;
  high: number;
  medium: number;
}

interface TenantRisk {
  tenant: string;
  score: number;
  tone: 'critical' | 'warning' | 'watch';
}

const metricCards: MetricCardDef[] = [
  {
    label: 'Mean Time to Detect (MTTD)',
    value: '12m',
    delta: '14% vs prev',
    direction: 'down',
    icon: Radar,
    bars: [100, 80, 84, 58, 42, 24],
  },
  {
    label: 'Mean Time to Respond (MTTR)',
    value: '45m',
    delta: '8% vs prev',
    direction: 'up',
    icon: TimerReset,
    bars: [48, 40, 48, 60, 82, 100],
  },
];

const severityByDay: SeverityDay[] = [
  { day: 'Mon', totalHeight: 80, critical: 10, high: 30, medium: 60 },
  { day: 'Tue', totalHeight: 65, critical: 5, high: 25, medium: 70 },
  { day: 'Wed', totalHeight: 95, critical: 20, high: 40, medium: 40 },
  { day: 'Thu', totalHeight: 50, critical: 0, high: 20, medium: 80 },
  { day: 'Fri', totalHeight: 70, critical: 15, high: 30, medium: 55 },
];

const tenantRisk: TenantRisk[] = [
  { tenant: 'GlobalFin Corp', score: 92, tone: 'critical' },
  { tenant: 'AeroDynamics LLC', score: 78, tone: 'warning' },
  { tenant: 'MediHealth Systems', score: 71, tone: 'warning' },
  { tenant: 'TechStart Inc', score: 45, tone: 'watch' },
  { tenant: 'LogisticsHub', score: 38, tone: 'watch' },
];

function toneClasses(tone: TenantRisk['tone']) {
  if (tone === 'critical') {
    return {
      text: 'text-rose-300',
      bar: 'bg-rose-400',
    };
  }

  if (tone === 'warning') {
    return {
      text: 'text-amber-300',
      bar: 'bg-amber-400',
    };
  }

  return {
    text: 'text-cyan-300',
    bar: 'bg-cyan-400',
  };
}

function panelStyle(): CSSProperties {
  return {
    backgroundColor: 'var(--theme-surface)',
    borderColor: 'var(--theme-border)',
  };
}

function MetricCard({ card }: { card: MetricCardDef }) {
  const Icon = card.icon;
  const TrendIcon = card.direction === 'down' ? ArrowDownRight : ArrowUpRight;
  const trendClass = card.direction === 'down' ? 'text-cyan-300' : 'text-rose-300';
  const activeBarClass = card.direction === 'down' ? 'bg-cyan-400' : 'bg-rose-400';

  return (
    <article className="rounded-[1.75rem] border p-5 shadow-[0_20px_60px_rgba(0,0,0,0.24)]" style={panelStyle()}>
      <header className="mb-4 flex items-start justify-between gap-4">
        <h3 className="max-w-[16rem] text-xs font-semibold uppercase tracking-[0.24em]" style={{ color: 'var(--theme-muted)' }}>
          {card.label}
        </h3>
        <div className="rounded-2xl border border-white/10 bg-white/5 p-2">
          <Icon className="h-5 w-5" style={{ color: 'var(--theme-muted)' }} />
        </div>
      </header>

      <div className="flex items-end gap-3">
        <div className="text-4xl font-black tracking-tight text-white sm:text-5xl">{card.value}</div>
        <div className={`mb-1 flex items-center gap-1 text-xs font-semibold uppercase tracking-[0.18em] ${trendClass}`}>
          <TrendIcon className="h-4 w-4" />
          <span>{card.delta}</span>
        </div>
      </div>

      <div className="mt-5 flex h-10 items-end gap-1 opacity-80">
        {card.bars.map((height, index) => (
          <div
            key={`${card.label}-${index}`}
            className={`h-full flex-1 rounded-t-sm ${index >= card.bars.length - 2 ? activeBarClass : 'bg-white/10'}`}
            style={{ height: `${height}%` }}
          />
        ))}
      </div>
    </article>
  );
}

function SeverityChart() {
  return (
    <section className="rounded-[1.75rem] border p-5 shadow-[0_20px_60px_rgba(0,0,0,0.24)]" style={panelStyle()}>
      <header className="mb-6 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h3 className="text-xs font-semibold uppercase tracking-[0.24em]" style={{ color: 'var(--theme-muted)' }}>
            Alert Volume by Severity
          </h3>
        </div>
        <div className="flex flex-wrap items-center gap-3 text-xs text-slate-300">
          <span className="flex items-center gap-1"><span className="h-2 w-2 rounded-full bg-rose-400" />Critical</span>
          <span className="flex items-center gap-1"><span className="h-2 w-2 rounded-full bg-amber-400" />High</span>
          <span className="flex items-center gap-1"><span className="h-2 w-2 rounded-full bg-cyan-400" />Medium</span>
        </div>
      </header>

      <div className="relative flex h-40 items-end gap-3 border-b border-white/10 pb-3 pl-6">
        <div className="absolute bottom-3 left-0 top-0 flex flex-col justify-between text-[10px] uppercase tracking-[0.18em]" style={{ color: 'var(--theme-muted)' }}>
          <span>1k</span>
          <span>500</span>
          <span>0</span>
        </div>
        {severityByDay.map((entry) => (
          <div key={entry.day} className="flex flex-1 flex-col items-stretch justify-end gap-0.5">
            <div className="flex flex-col justify-end overflow-hidden rounded-t-md" style={{ height: `${entry.totalHeight}%` }}>
              <div className="bg-rose-400" style={{ height: `${entry.critical}%` }} />
              <div className="bg-amber-400" style={{ height: `${entry.high}%` }} />
              <div className="bg-cyan-400" style={{ height: `${entry.medium}%` }} />
            </div>
          </div>
        ))}
      </div>

      <div className="mt-3 grid grid-cols-5 gap-3 pl-6 text-center text-[10px] uppercase tracking-[0.18em]" style={{ color: 'var(--theme-muted)' }}>
        {severityByDay.map((entry) => (
          <span key={entry.day}>{entry.day}</span>
        ))}
      </div>
    </section>
  );
}

function ThreatMapPanel({ onNavigate }: Pick<ShellProps, 'onNavigate'>) {
  return (
    <section className="rounded-[1.75rem] border p-5 shadow-[0_20px_60px_rgba(0,0,0,0.24)]" style={panelStyle()}>
      <header className="mb-4 flex items-center justify-between gap-3">
        <h3 className="text-xs font-semibold uppercase tracking-[0.24em]" style={{ color: 'var(--theme-muted)' }}>
          Active Threat Origins
        </h3>
        <button
          type="button"
          className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs font-semibold uppercase tracking-[0.16em] text-cyan-200 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
          onClick={() => onNavigate?.('global-attack-map')}
        >
          Open map
        </button>
      </header>

      <div className="relative min-h-[300px] overflow-hidden rounded-[1.25rem] border border-white/10 bg-[radial-gradient(circle_at_18%_22%,rgba(34,211,238,0.18),transparent_18%),radial-gradient(circle_at_78%_28%,rgba(248,113,113,0.18),transparent_16%),radial-gradient(circle_at_64%_70%,rgba(59,130,246,0.16),transparent_20%),linear-gradient(180deg,rgba(2,6,23,0.96),rgba(15,23,42,0.88))]">
        <div className="absolute inset-x-[8%] top-[36%] h-px bg-white/10" />
        <div className="absolute left-[18%] top-[26%] h-24 w-40 rounded-full border border-cyan-400/15" />
        <div className="absolute right-[16%] top-[22%] h-20 w-36 rounded-full border border-rose-400/20" />
        <div className="absolute left-[34%] top-[46%] h-28 w-56 rounded-full border border-blue-400/15" />
        <div className="absolute left-[20%] top-[42%] h-2.5 w-2.5 rounded-full bg-cyan-300 shadow-[0_0_24px_rgba(34,211,238,0.65)]" />
        <div className="absolute left-[48%] top-[34%] h-3 w-3 rounded-full bg-rose-400 shadow-[0_0_26px_rgba(248,113,113,0.7)]" />
        <div className="absolute right-[24%] top-[48%] h-2.5 w-2.5 rounded-full bg-blue-300 shadow-[0_0_24px_rgba(96,165,250,0.65)]" />
        <div className="absolute left-[26%] top-[44%] h-px w-[28%] rotate-[8deg] bg-gradient-to-r from-cyan-400 via-cyan-200 to-transparent opacity-80" />
        <div className="absolute left-[48%] top-[36%] h-px w-[22%] rotate-[14deg] bg-gradient-to-r from-rose-400 via-amber-200 to-transparent opacity-80" />
        <div className="absolute bottom-4 right-4 rounded-2xl border border-white/10 bg-slate-950/75 p-4 backdrop-blur-xl">
          <div className="text-[11px] font-semibold uppercase tracking-[0.2em]" style={{ color: 'var(--theme-muted)' }}>
            Top Vector
          </div>
          <div className="mt-2 flex items-center gap-2 text-sm font-semibold text-rose-300">
            <Globe className="h-4 w-4" />
            <span>DDoS Amplification</span>
          </div>
        </div>
      </div>
    </section>
  );
}

function TenantRiskPanel({ onOpenDrawer }: Pick<ShellProps, 'onOpenDrawer'>) {
  return (
    <section className="rounded-[1.75rem] border p-5 shadow-[0_20px_60px_rgba(0,0,0,0.24)]" style={panelStyle()}>
      <header className="mb-4 flex items-center justify-between gap-3">
        <h3 className="text-xs font-semibold uppercase tracking-[0.24em]" style={{ color: 'var(--theme-muted)' }}>
          Top At-Risk Tenants
        </h3>
        <TriangleAlert className="h-5 w-5 text-amber-300" />
      </header>

      <div className="space-y-4">
        {tenantRisk.map((tenant) => {
          const tone = toneClasses(tenant.tone);

          return (
            <button
              key={tenant.tenant}
              type="button"
              className="w-full rounded-2xl border border-white/10 bg-white/[0.03] px-4 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: tenant.tenant,
                  summary: 'Open tenant risk posture snapshot.',
                  detail: `Current risk score: ${tenant.score}/100`,
                  module: 'reports',
                })
              }
            >
              <div className="mb-2 flex items-center justify-between gap-3 text-sm">
                <span className="truncate pr-2 text-white">{tenant.tenant}</span>
                <span className={`font-mono text-xs font-semibold ${tone.text}`}>{tenant.score}/100</span>
              </div>
              <div className="h-2 overflow-hidden rounded-full bg-white/10">
                <div className={`h-full rounded-full ${tone.bar}`} style={{ width: `${tenant.score}%` }} />
              </div>
            </button>
          );
        })}
      </div>
    </section>
  );
}

export default function ReportsEvidence({ onNavigate, onOpenDrawer }: ShellProps) {
  return (
    <WorkspaceShell
      title="Executive Analytics"
      subtitle="Global security posture and operational performance overview."
    >
      <section className="flex flex-wrap items-center justify-between gap-3 rounded-[1.75rem] border px-5 py-4 shadow-[0_18px_50px_rgba(0,0,0,0.2)]" style={panelStyle()}>
        <div className="flex flex-wrap items-center gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs font-semibold uppercase tracking-[0.18em] text-cyan-200">
            Executive View
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs font-semibold uppercase tracking-[0.18em] text-slate-300">
            Enterprise dark mode
          </span>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            className="inline-flex items-center gap-2 rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm text-slate-200 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'command',
                title: 'Last 30 Days',
                summary: 'Adjust executive analytics timeframe.',
                detail: 'Preset range selector for reporting and analytics.',
                module: 'reports',
              })
            }
          >
            <CalendarRange className="h-4 w-4 text-slate-400" />
            <span>Last 30 Days</span>
          </button>
          <button
            type="button"
            className="inline-flex items-center gap-2 rounded-2xl border border-cyan-400/20 bg-cyan-400/15 px-4 py-2 text-sm font-semibold text-cyan-100 transition hover:bg-cyan-400/20"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Export Executive Analytics',
                summary: 'Generate a board-ready PDF export.',
                detail: 'Use the reporting pipeline to package KPI, threat, and tenant risk snapshots.',
                module: 'reports',
              })
            }
          >
            <Download className="h-4 w-4" />
            <span>Export PDF</span>
          </button>
        </div>
      </section>

      <section className="grid grid-cols-1 gap-5 xl:grid-cols-12">
        <div className="grid grid-cols-1 gap-5 md:grid-cols-2 xl:col-span-6">
          {metricCards.map((card) => (
            <MetricCard key={card.label} card={card} />
          ))}
        </div>
        <div className="xl:col-span-6">
          <SeverityChart />
        </div>
        <div className="xl:col-span-8">
          <ThreatMapPanel onNavigate={onNavigate} />
        </div>
        <div className="xl:col-span-4">
          <TenantRiskPanel onOpenDrawer={onOpenDrawer} />
        </div>
      </section>

      <section className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <article className="rounded-[1.5rem] border p-4" style={panelStyle()}>
          <div className="flex items-center gap-3">
            <ShieldAlert className="h-5 w-5 text-cyan-300" />
            <div>
              <h3 className="text-sm font-semibold text-white">Operational Signal</h3>
              <p className="mt-1 text-sm text-slate-400">Detection time is improving while response latency still needs review.</p>
            </div>
          </div>
        </article>
        <article className="rounded-[1.5rem] border p-4" style={panelStyle()}>
          <div className="text-xs font-semibold uppercase tracking-[0.2em]" style={{ color: 'var(--theme-muted)' }}>
            Highest Exposure
          </div>
          <p className="mt-2 text-lg font-semibold text-white">GlobalFin Corp remains above the critical tenant risk threshold.</p>
        </article>
        <article className="rounded-[1.5rem] border p-4" style={panelStyle()}>
          <div className="text-xs font-semibold uppercase tracking-[0.2em]" style={{ color: 'var(--theme-muted)' }}>
            Recommended Action
          </div>
          <p className="mt-2 text-lg font-semibold text-white">Prioritize response automation tuning for high-severity alert surges.</p>
        </article>
      </section>
    </WorkspaceShell>
  );
}
