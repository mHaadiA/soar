import { useEffect, useMemo, useState } from 'react';
import { AlertTriangle, ChevronRight, Gauge, RefreshCw, Shield, Target, Database } from 'lucide-react';
import { format } from 'date-fns';
import { api } from '../../services/api';
import type { Asset, CloudResource, HoneyPot, Integration, ModuleId, ShellProps, ThreatEvent, ThreatIntelligence } from '../../types';

interface DashboardProps extends ShellProps {
  refreshNonce?: number;
  autonomyMode?: 'observe' | 'assist' | 'containment';
}

type MapMode = 'global' | 'regional' | 'containment';

function severityDot(s: string) {
  if (s === 'critical') return 'bg-soc-red';
  if (s === 'high') return 'bg-soc-amber';
  if (s === 'medium') return 'bg-soc-blue';
  return 'bg-emerald-400';
}

function SeverityBadge({ severity }: { severity: string }) {
  const color = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return (
    <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${color}`}>
      {severity}
    </span>
  );
}

function SparkLine({ values }: { values: number[] }) {
  const max = Math.max(...values);
  const min = Math.min(...values);
  const range = Math.max(1, max - min);
  const w = 100, h = 40;
  const pts = values.map((v, i) => {
    const x = (i / (values.length - 1)) * w;
    const y = h - ((v - min) / range) * (h - 8) - 4;
    return `${x},${y}`;
  }).join(' ');
  const area = `0,${h} ` + pts + ` ${w},${h}`;
  return (
    <svg viewBox={`0 0 ${w} ${h}`} className="h-10 w-full" preserveAspectRatio="none">
      <defs>
        <linearGradient id="sparkGrad" x1="0" x2="0" y1="0" y2="1">
          <stop offset="0%" stopColor="#58a6ff" stopOpacity="0.3" />
          <stop offset="100%" stopColor="#58a6ff" stopOpacity="0" />
        </linearGradient>
      </defs>
      <polygon points={area} fill="url(#sparkGrad)" />
      <polyline fill="none" stroke="#58a6ff" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" points={pts} />
    </svg>
  );
}

export default function Dashboard({
  onNavigate, onOpenDrawer, onRefresh, refreshNonce, autonomyMode = 'assist'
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
    const activeThreats = threats.filter((t) => t.status === 'active').length;
    const criticalThreats = threats.filter((t) => t.severity === 'critical').length;
    const assetRisk = assets.length ? Math.round(assets.reduce((s, a) => s + a.riskScore, 0) / assets.length) : 0;
    const integrationHealth = integrations.length ? Math.round(integrations.reduce((s, i) => s + i.healthScore, 0) / integrations.length) : 0;
    return { activeThreats, criticalThreats, assetRisk, integrationHealth };
  }, [threats, assets, integrations]);

  const trendSeries = useMemo(() => {
    const pts = threats.slice(0, 8).reverse().map((e) =>
      e.severity === 'critical' ? 100 : e.severity === 'high' ? 72 : e.severity === 'medium' ? 48 : 24
    );
    return pts.length ? pts : [20, 26, 22, 28, 24, 30, 26, 32];
  }, [threats]);

  const mitreRows: Array<[string, number]> = [
    ['Initial Access', 84], ['Execution', 76], ['Persistence', 68],
    ['Privilege Escalation', 59], ['Defense Evasion', 72], ['Credential Access', 88]
  ];

  const watchlist = [
    { label: 'Critical assets', value: assets.filter((a) => a.criticality === 'critical').length, target: 'assets' as ModuleId },
    { label: 'Healthy integrations', value: integrations.filter((i) => i.status === 'connected').length, target: 'integrations' as ModuleId },
    { label: 'Triggered honeypots', value: honeypots.filter((h) => h.status === 'triggered').length, target: 'honeypots' as ModuleId },
    { label: 'IOC corpus', value: intel.length, target: 'threat-intel' as ModuleId }
  ];

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Page header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Mission Control</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Live SOC orchestration — threat pressure, posture, and response queue.</p>
        </div>
        <div className="flex items-center gap-2">
          <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${loading ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber' : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400'}`}>
            {loading ? 'Syncing' : 'Live'}
          </span>
          <span className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim capitalize">{autonomyMode}</span>
          <button
            className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-3 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
            onClick={() => onRefresh?.()}
          >
            <RefreshCw className="h-3.5 w-3.5" /> Refresh
          </button>
        </div>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active Threats', value: stats.activeThreats, icon: AlertTriangle, nav: 'alerts' as ModuleId, accent: 'text-soc-red' },
          { label: 'Critical Threats', value: stats.criticalThreats, icon: Target, nav: 'alerts' as ModuleId, accent: 'text-soc-amber' },
          { label: 'Asset Risk Avg', value: stats.assetRisk, icon: Gauge, nav: 'assets' as ModuleId, accent: 'text-soc-blue' },
          { label: 'Integration Health', value: `${stats.integrationHealth}%`, icon: Shield, nav: 'integrations' as ModuleId, accent: 'text-emerald-400' }
        ].map((m) => {
          const Icon = m.icon;
          return (
            <button key={m.label} className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`} onClick={() => onNavigate?.(m.nav)}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{m.label}</span>
                <Icon className={`h-4 w-4 ${m.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{m.value}</div>
            </button>
          );
        })}
      </div>

      {/* Main content grid */}
      <div className="grid gap-4 xl:grid-cols-[1.35fr_0.95fr]">
        {/* Attack map */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div>
              <div className="text-sm font-semibold text-soc-text">Attack Map</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Live regional attack signal</div>
            </div>
            <div className="flex gap-1">
              {(['global', 'regional', 'containment'] as MapMode[]).map((mode) => (
                <button
                  key={mode}
                  className={`rounded px-2.5 py-1 text-[11px] font-semibold capitalize transition ${mapMode === mode ? 'bg-soc-blue/15 text-soc-blue' : 'text-soc-text-dim hover:bg-soc-container-high hover:text-soc-text'}`}
                  onClick={() => setMapMode(mode)}
                >{mode}</button>
              ))}
            </div>
          </div>
          <div className="overflow-hidden rounded-lg border border-soc-border bg-soc-surface">
            <svg viewBox="0 0 960 420" className="h-[260px] w-full">
              <defs>
                <radialGradient id="mapGlow" cx="50%" cy="50%" r="60%">
                  <stop offset="0%" stopColor="rgba(88,166,255,0.2)" />
                  <stop offset="100%" stopColor="rgba(88,166,255,0)" />
                </radialGradient>
                <linearGradient id="routeGrad" x1="0%" x2="100%">
                  <stop offset="0%" stopColor="#58a6ff" stopOpacity="0.15" />
                  <stop offset="50%" stopColor="#58a6ff" stopOpacity="0.6" />
                  <stop offset="100%" stopColor="#58a6ff" stopOpacity="0.15" />
                </linearGradient>
              </defs>
              <circle cx="480" cy="210" r="150" fill="url(#mapGlow)" />
              <path d="M180 140 C 330 110, 520 120, 790 190" stroke="url(#routeGrad)" strokeWidth="1.5" fill="none" />
              <path d="M160 300 C 320 340, 530 350, 790 250" stroke="url(#routeGrad)" strokeWidth="1.5" fill="none" />
              <path d="M260 100 C 430 170, 570 220, 730 300" stroke="url(#routeGrad)" strokeWidth="1.5" fill="none" />
              <circle cx="210" cy="140" r="6" fill="#ffb4ab" />
              <circle cx="450" cy="220" r="20" fill="rgba(88,166,255,0.06)" stroke="rgba(88,166,255,0.4)" strokeWidth="1.5" />
              <circle cx="700" cy="300" r="8" fill="#4ade80" />
              <text x="450" y="226" textAnchor="middle" fill="#c0c7d4" fontSize="12" fontWeight="500">
                {mapMode === 'global' ? 'Global pulse' : mapMode === 'regional' ? 'Regional focus' : 'Containment zone'}
              </text>
            </svg>
            <div className="flex items-center justify-between border-t border-soc-border px-4 py-2">
              <span className="text-[11px] text-soc-text-dim">Sources: Syslog, Integrations</span>
              <span className="font-soc-mono text-[11px] text-soc-text-dim">Last event: {threats[0] ? format(threats[0].timestamp, 'HH:mm:ss') : '--:--:--'}</span>
            </div>
          </div>
        </div>

        {/* Threat trend + watchlist */}
        <div className="flex flex-col gap-4">
          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Threat Trend</div>
              <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim">{threats.length} events</span>
            </div>
            <div className="rounded-lg border border-soc-border bg-soc-surface px-3 py-2">
              <SparkLine values={trendSeries} />
              <div className="mt-1 grid grid-cols-4 gap-1 text-[10px] text-soc-border-light">
                <span>Low: 25</span><span>Med: 50</span><span>High: 75</span><span>Crit: 100</span>
              </div>
            </div>
          </div>
          <div className={`${card} flex-1 p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Watchlist</div>
            <div className="space-y-1.5">
              {watchlist.map((item) => (
                <button
                  key={item.label}
                  className="flex h-10 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={() => onNavigate?.(item.target)}
                >
                  <span className="text-sm text-soc-text-dim">{item.label}</span>
                  <span className="text-sm font-semibold text-soc-text">{item.value}</span>
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* Alert feed + MITRE */}
      <div className="grid gap-4 xl:grid-cols-[1.2fr_1fr]">
        {/* Alert feed */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div className="text-sm font-semibold text-soc-text">Alert Feed</div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('alerts')}
            >Open alerts</button>
          </div>
          <div className="space-y-2">
            {threats.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-6 text-sm text-soc-border-light">
                Waiting for telemetry.
              </div>
            ) : (
              threats.slice(0, 4).map((threat) => (
                <div key={threat.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                  <div className="flex items-center justify-between gap-3">
                    <div className="flex items-center gap-2 min-w-0">
                      <span className={`h-2 w-2 shrink-0 rounded-full ${severityDot(threat.severity)}`} />
                      <span className="truncate text-sm font-medium text-soc-text">{threat.type}</span>
                    </div>
                    <SeverityBadge severity={threat.severity} />
                  </div>
                  <div className="mt-1.5 pl-4 text-xs text-soc-text-dim">{threat.description}</div>
                  <div className="mt-2 flex gap-1.5 pl-4">
                    <button
                      className="rounded border border-soc-border bg-soc-container px-2 py-1 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: threat.type, summary: 'Inspect full event packet.', detail: threat.description, module: 'threat-intel' })}
                    >Packet</button>
                    <button
                      className="rounded border border-soc-border bg-soc-container px-2 py-1 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                      onClick={() => onOpenDrawer?.({ kind: 'approval', title: `Triage ${threat.type}`, summary: 'Open triage workflow.', detail: threat.indicators.join(', '), module: 'threat-hunting' })}
                    >Triage</button>
                    <span className="ml-auto font-soc-mono text-[10px] text-soc-border-light">{format(threat.timestamp, 'HH:mm:ss')}</span>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>

        {/* MITRE */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div className="text-sm font-semibold text-soc-text">MITRE Coverage</div>
            <span className="rounded border border-emerald-400/30 bg-emerald-400/10 px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-emerald-400">coverage</span>
          </div>
          <div className="space-y-2">
            {mitreRows.map(([label, score]) => (
              <button
                key={label}
                className="flex w-full items-center gap-3 rounded-lg border border-soc-border bg-soc-surface px-3 py-2.5 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                onClick={() => onOpenDrawer?.({ kind: 'packet', title: `${label} detail`, summary: 'MITRE coverage details.', detail: `Coverage score ${score}%` })}
              >
                <span className="w-36 shrink-0 text-xs text-soc-text-dim">{label}</span>
                <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-soc-border/40">
                  <div
                    className={`h-full rounded-full ${score > 80 ? 'bg-emerald-400' : score > 65 ? 'bg-soc-amber' : 'bg-soc-red'}`}
                    style={{ width: `${score}%` }}
                  />
                </div>
                <span className="w-8 shrink-0 text-right text-xs font-semibold text-soc-text">{score}</span>
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* Bottom bar */}
      <div className={`${card} flex items-center justify-between p-3`}>
        <div className="flex items-center gap-4">
          {watchlist.map((item) => (
            <div key={item.label} className="flex items-center gap-1.5">
              <span className="text-[11px] text-soc-text-dim">{item.label}</span>
              <span className="text-[11px] font-semibold text-soc-text">{item.value}</span>
            </div>
          ))}
          <span className="text-[11px] text-soc-text-dim">{cloudResources.length} cloud resources</span>
        </div>
        <button
          className="flex items-center gap-1.5 rounded-lg border border-soc-border bg-soc-surface px-3 py-1.5 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
          onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Executive Snapshot', summary: 'Concise posture summary.', detail: `Assets ${assets.length}, Integrations ${integrations.length}, Honeypots ${honeypots.length}, IOCs ${intel.length}.` })}
        >
          <Database className="h-3.5 w-3.5" />
          Snapshot
          <ChevronRight className="h-3 w-3" />
        </button>
      </div>
    </div>
  );
}
