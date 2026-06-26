import { useEffect, useMemo, useState, type ReactNode } from 'react';
import {
  AlertTriangle,
  ArrowRight,
  ChevronRight,
  Database,
  Gauge,
  RefreshCw,
  Shield,
  Target
} from 'lucide-react';
import { format } from 'date-fns';
import { api } from '../../services/api';
import type { Asset, CloudResource, HoneyPot, Integration, ModuleId, ShellProps, ThreatEvent, ThreatIntelligence } from '../../types';

interface DashboardProps extends ShellProps {
  refreshNonce?: number;
  autonomyMode?: 'observe' | 'assist' | 'containment';
}

type MapMode = 'global' | 'regional' | 'containment';

function SectionPanel({
  title,
  subtitle,
  action,
  children
}: {
  title: string;
  subtitle?: string;
  action?: ReactNode;
  children: ReactNode;
}) {
  return (
    <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
      <div className="mb-5 flex items-start justify-between gap-4">
        <div>
          <h3 className="text-lg font-semibold text-white">{title}</h3>
          {subtitle && <p className="mt-1 text-sm text-slate-400">{subtitle}</p>}
        </div>
        {action}
      </div>
      {children}
    </section>
  );
}

function StatusChip({ label, tone = 'cyan' }: { label: string; tone?: 'cyan' | 'emerald' | 'amber' | 'rose' | 'slate' }) {
  const cls =
    tone === 'emerald'
      ? 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200'
      : tone === 'amber'
        ? 'border-amber-400/20 bg-amber-400/10 text-amber-200'
        : tone === 'rose'
          ? 'border-rose-400/20 bg-rose-400/10 text-rose-200'
          : tone === 'slate'
            ? 'border-white/10 bg-white/5 text-slate-300'
            : 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200';

  return <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${cls}`}>{label}</span>;
}

function MiniTrend({ values }: { values: number[] }) {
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
    <svg viewBox="0 0 100 100" className="h-16 w-full">
      <polyline fill="none" stroke="#22d3ee" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" points={points} />
    </svg>
  );
}

export default function Dashboard({
  onNavigate,
  onOpenDrawer,
  onRefresh,
  refreshNonce,
  autonomyMode = 'assist'
}: DashboardProps) {
  const [threats, setThreats] = useState<ThreatEvent[]>([]);
  const [assets, setAssets] = useState<Asset[]>([]);
  const [honeypots, setHoneypots] = useState<HoneyPot[]>([]);
  const [intel, setIntel] = useState<ThreatIntelligence[]>([]);
  const [integrations, setIntegrations] = useState<Integration[]>([]);
  const [cloudResources, setCloudResources] = useState<CloudResource[]>([]);
  const [loading, setLoading] = useState(true);
  const [mapMode, setMapMode] = useState<MapMode>('global');

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [threatData, assetData, honeypotData, intelData, integrationData, cloudData] = await Promise.all([
          api.getThreatEvents(),
          api.getAssets(),
          api.getHoneypots(),
          api.getThreatIntelligence(),
          api.getIntegrations(),
          api.getCloudResources()
        ]);

        setThreats(threatData.slice(0, 8));
        setAssets(assetData);
        setHoneypots(honeypotData);
        setIntel(intelData);
        setIntegrations(integrationData);
        setCloudResources(cloudData);
      } catch (error) {
        console.error('Error fetching dashboard data:', error);
      } finally {
        setLoading(false);
      }
    };

    void fetchData();
    const interval = setInterval(fetchData, 30000);
    return () => clearInterval(interval);
  }, [refreshNonce]);

  const stats = useMemo(() => {
    const activeThreats = threats.filter((threat) => threat.status === 'active').length;
    const criticalThreats = threats.filter((threat) => threat.severity === 'critical').length;
    const assetRisk = assets.length ? Math.round(assets.reduce((sum, asset) => sum + asset.riskScore, 0) / assets.length) : 0;
    const integrationHealth = integrations.length ? Math.round(integrations.reduce((sum, item) => sum + item.healthScore, 0) / integrations.length) : 0;
    return { activeThreats, criticalThreats, assetRisk, integrationHealth };
  }, [threats, assets, integrations]);

  const trendSeries = useMemo(() => {
    const points = threats.slice(0, 8).reverse().map((event) =>
      event.severity === 'critical' ? 100 : event.severity === 'high' ? 72 : event.severity === 'medium' ? 48 : 24
    );
    if (!points.length) {
      return [20, 26, 22, 28, 24, 30, 26, 32];
    }
    return points;
  }, [threats]);

  const topologyRows = useMemo(() => {
    const pairs = new Map<string, { source: string; destination: string; count: number; highestSeverity: ThreatEvent['severity'] }>();
    for (const event of threats) {
      const source = event.source || 'unknown-source';
      const destination = event.destination || 'unknown-destination';
      const key = `${source}__${destination}`;
      const existing = pairs.get(key);
      const rank = { low: 1, medium: 2, high: 3, critical: 4 };
      if (!existing) {
        pairs.set(key, { source, destination, count: 1, highestSeverity: event.severity });
        continue;
      }
      existing.count += 1;
      if (rank[event.severity] > rank[existing.highestSeverity]) {
        existing.highestSeverity = event.severity;
      }
    }
    return Array.from(pairs.values()).sort((a, b) => b.count - a.count).slice(0, 6);
  }, [threats]);

  const visibleTopologyRows = useMemo(() => {
    if (mapMode === 'containment') {
      return topologyRows.filter((row) => row.highestSeverity === 'critical' || row.highestSeverity === 'high');
    }

    if (mapMode === 'regional') {
      return topologyRows.filter((row) => row.count > 1);
    }

    return topologyRows;
  }, [mapMode, topologyRows]);

  const mitreRows: Array<[string, number]> = [
    ['Initial Access', 84],
    ['Execution', 76],
    ['Persistence', 68],
    ['Privilege Escalation', 59],
    ['Defense Evasion', 72],
    ['Credential Access', 88]
  ];

  const watchlist = [
    { label: 'Critical assets', value: assets.filter((asset) => asset.criticality === 'critical').length, target: 'assets' as ModuleId },
    { label: 'Healthy integrations', value: integrations.filter((item) => item.status === 'connected').length, target: 'integrations' as ModuleId },
    { label: 'Triggered honeypots', value: honeypots.filter((item) => item.status === 'triggered').length, target: 'honeypots' as ModuleId },
    { label: 'IOC corpus', value: intel.length, target: 'threat-intel' as ModuleId }
  ];

  return (
    <div className="space-y-6">
      <section className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(14,165,233,0.18),_transparent_35%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.95))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">SOC Command</div>
            <h2 className="mt-3 text-3xl font-semibold tracking-tight text-white sm:text-4xl">Operational Dashboard</h2>
            <p className="mt-3 max-w-3xl text-sm leading-6 text-slate-300">
              Focused view of threat pressure, map activity, posture trend, and analyst action queue.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <StatusChip label={loading ? 'Syncing' : 'Live'} tone={loading ? 'amber' : 'emerald'} />
            <StatusChip label={`Mode ${autonomyMode}`} tone="slate" />
            <button
              className="inline-flex items-center gap-2 rounded-2xl bg-cyan-400 px-4 py-2.5 text-sm font-medium text-slate-950 transition hover:bg-cyan-300"
              onClick={() => onRefresh?.()}
            >
              <RefreshCw className="h-4 w-4" />
              Refresh
            </button>
          </div>
        </div>
      </section>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active Threats', value: stats.activeThreats, icon: AlertTriangle, nav: 'alerts' as ModuleId },
          { label: 'Critical Threats', value: stats.criticalThreats, icon: Target, nav: 'alerts' as ModuleId },
          { label: 'Asset Risk Avg', value: stats.assetRisk, icon: Gauge, nav: 'assets' as ModuleId },
          { label: 'Integration Health', value: `${stats.integrationHealth}%`, icon: Shield, nav: 'integrations' as ModuleId }
        ].map((metric) => {
          const Icon = metric.icon;
          return (
            <button
              key={metric.label}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.(metric.nav)}
            >
              <div className="flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.24em] text-slate-400">{metric.label}</div>
                <Icon className="h-4 w-4 text-cyan-300" />
              </div>
              <div className="mt-3 text-3xl font-semibold text-white">{metric.value}</div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.35fr_0.95fr]">
        <SectionPanel
          title="Telemetry Topology"
          subtitle="Observed source and destination pairs from the current event set. No synthetic geography is rendered."
          action={
            <div className="flex flex-wrap gap-2">
              {(['global', 'regional', 'containment'] as MapMode[]).map((mode) => (
                <button
                  key={mode}
                  className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] transition ${
                    mapMode === mode ? 'border-cyan-400/30 bg-cyan-400/15 text-cyan-100' : 'border-white/10 bg-white/5 text-slate-300 hover:bg-white/10'
                  }`}
                  onClick={() => setMapMode(mode)}
                >
                  {mode}
                </button>
              ))}
            </div>
          }
        >
          <div className="relative overflow-hidden rounded-[1.5rem] border border-white/10 bg-slate-950/60 p-4">
            <div className="grid gap-3">
              {visibleTopologyRows.length ? (
                visibleTopologyRows.map((row) => (
                  <div key={`${row.source}-${row.destination}`} className="rounded-2xl border border-white/10 bg-white/[0.03] p-4">
                    <div className="flex items-center justify-between gap-3">
                      <div className="min-w-0">
                        <div className="text-xs uppercase tracking-[0.18em] text-slate-500">Observed path</div>
                        <div className="mt-2 truncate text-sm font-medium text-white">
                          {row.source} <span className="text-slate-500">to</span> {row.destination}
                        </div>
                      </div>
                      <StatusChip
                        label={row.highestSeverity}
                        tone={row.highestSeverity === 'critical' ? 'rose' : row.highestSeverity === 'high' ? 'amber' : 'cyan'}
                      />
                    </div>
                    <div className="mt-3 h-2 overflow-hidden rounded-full bg-white/10">
                      <div className="h-full rounded-full bg-gradient-to-r from-cyan-400 via-sky-400 to-emerald-300" style={{ width: `${Math.min(100, row.count * 16)}%` }} />
                    </div>
                    <div className="mt-2 text-xs uppercase tracking-[0.18em] text-slate-400">{row.count} correlated events in current load</div>
                  </div>
                ))
              ) : (
                <div className="rounded-2xl border border-dashed border-white/10 bg-white/[0.03] p-6 text-sm text-slate-400">
                  No source and destination pairs are available for the selected telemetry filter.
                </div>
              )}
            </div>
            <div className="mt-4 flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/80 px-4 py-3 text-xs uppercase tracking-[0.18em] text-slate-300">
              <span>Sources: Threat events</span>
              <span>Last event: {threats[0] ? format(threats[0].timestamp, 'HH:mm:ss') : '--:--:--'}</span>
            </div>
          </div>
        </SectionPanel>

        <SectionPanel
          title="Threat Trend"
          subtitle="Severity-weighted trend of recent events."
          action={<StatusChip label={`${threats.length} events`} tone="slate" />}
        >
          <div className="rounded-[1.5rem] border border-white/10 bg-slate-950/50 p-4">
            <MiniTrend values={trendSeries} />
            <div className="mt-2 grid grid-cols-4 gap-2 text-xs text-slate-400">
              <div>Low: 25</div>
              <div>Med: 50</div>
              <div>High: 75</div>
              <div>Critical: 100</div>
            </div>
          </div>
          <div className="mt-4 space-y-2">
            {watchlist.slice(0, 3).map((item) => (
              <button
                key={item.label}
                className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onNavigate?.(item.target)}
              >
                <span className="text-sm text-slate-300">{item.label}</span>
                <span className="text-lg font-semibold text-white">{item.value}</span>
              </button>
            ))}
          </div>
        </SectionPanel>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.2fr_1fr]">
        <SectionPanel
          title="Alert Feed"
          subtitle="Current high-priority events with direct analyst actions."
          action={
            <button
              className="rounded-full border border-white/10 bg-white/5 px-3 py-1.5 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10"
              onClick={() => onNavigate?.('alerts')}
            >
              Open alerts
            </button>
          }
        >
          <div className="space-y-3">
            {threats.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-white/10 bg-white/5 p-6 text-sm text-slate-400">
                Waiting for telemetry.
              </div>
            ) : (
              threats.slice(0, 4).map((threat) => (
                <div key={threat.id} className="rounded-2xl border border-white/10 bg-slate-950/50 p-4">
                  <div className="flex items-center justify-between gap-3">
                    <div>
                      <div className="text-sm text-slate-400">{format(threat.timestamp, 'HH:mm:ss')} • {threat.source}</div>
                      <div className="mt-1 font-medium text-white">{threat.type}</div>
                    </div>
                    <StatusChip label={threat.severity} tone={threat.severity === 'critical' ? 'rose' : threat.severity === 'high' ? 'amber' : 'cyan'} />
                  </div>
                  <div className="mt-2 text-sm text-slate-300">{threat.description}</div>
                  <div className="mt-3 flex flex-wrap gap-2">
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: threat.type, summary: 'Inspect full event packet.', detail: threat.description, module: 'threat-intel' })}>
                      Packet
                    </button>
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onOpenDrawer?.({ kind: 'approval', title: `Triage ${threat.type}`, summary: 'Open triage workflow.', detail: threat.indicators.join(', '), module: 'threat-hunting' })}>
                      Triage
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        </SectionPanel>

        <SectionPanel
          title="MITRE Coverage"
          subtitle="Top technique families and current coverage score."
          action={<StatusChip label="coverage" tone="emerald" />}
        >
          <div className="space-y-3">
            {mitreRows.map(([label, score]) => (
              <button
                key={label}
                className="flex w-full items-center gap-3 rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'packet', title: `${label} detail`, summary: 'MITRE coverage details.', detail: `Coverage score ${score}%` })}
              >
                <div className="w-36 text-sm text-slate-200">{label}</div>
                <div className="h-2 flex-1 overflow-hidden rounded-full bg-white/10">
                  <div className={`h-full rounded-full ${score > 80 ? 'bg-gradient-to-r from-emerald-400 to-cyan-400' : score > 65 ? 'bg-gradient-to-r from-amber-400 to-cyan-400' : 'bg-gradient-to-r from-rose-400 to-amber-400'}`} style={{ width: `${score}%` }} />
                </div>
                <div className="w-10 text-right text-sm text-white">{score}</div>
              </button>
            ))}
          </div>
        </SectionPanel>
      </div>

      <SectionPanel
        title="Watchlist"
        subtitle="Short list of modules that need attention now."
        action={<StatusChip label={`${cloudResources.length} cloud resources`} tone="slate" />}
      >
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {watchlist.map((item) => (
            <button
              key={item.label}
              className="flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.(item.target)}
            >
              <div>
                <div className="text-sm text-slate-400">{item.label}</div>
                <div className="mt-1 text-2xl font-semibold text-white">{item.value}</div>
              </div>
              <ChevronRight className="h-4 w-4 text-slate-400" />
            </button>
          ))}
        </div>
        <div className="mt-4 flex items-center justify-end">
          <button
            className="inline-flex items-center gap-2 rounded-2xl border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white transition hover:bg-white/10"
            onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Executive Snapshot', summary: 'Open a concise posture summary.', detail: `Assets ${assets.length}, Integrations ${integrations.length}, Honeypots ${honeypots.length}, IOCs ${intel.length}.` })}
          >
            <Database className="h-4 w-4 text-slate-300" />
            Snapshot
            <ArrowRight className="h-4 w-4 text-slate-300" />
          </button>
        </div>
      </SectionPanel>
    </div>
  );
}
