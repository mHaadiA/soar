import { useEffect, useState } from 'react';
import {
  AlertTriangle,
  Boxes,
  Cloud,
  Database,
  Download,
  Monitor,
  Network,
  RefreshCw,
  Search,
  Server,
  ShieldCheck
} from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import EmptyState from '../../Soc/EmptyState';
import ErrorState from '../../Soc/ErrorState';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type AssetRow = {
  id: string;
  hostname: string | null;
  sourceIp: string | null;
  assetType: string | null;
  os: string | null;
  location: string | null;
  sourceType: string | null;
  owner: string | null;
  criticality: string | null;
  parserStatus: string | null;
  onboardingStatus: string | null;
  lastSeen: string | null;
  events24h: number;
  health: string | null;
  riskScore: number;
  linkedAlerts: number;
  linkedVulnerabilities: number;
  linkedRolloutWave: string | null;
};

type AssetSummary = {
  total: number;
  online: number;
  offline: number;
  highRisk: number;
  vulnerable: number;
  baselineDrift: number;
};

type HealthFilter = 'all' | 'online' | 'offline' | 'compromised' | 'maintenance';
type OsFilter = 'all' | 'windows' | 'linux' | 'macos' | 'other';
type CriticalityFilter = 'all' | 'critical' | 'high' | 'medium' | 'low';

function clampRisk(score: number | null | undefined) {
  if (!Number.isFinite(score)) {
    return 0;
  }

  return Math.max(0, Math.min(100, Math.round(Number(score))));
}

function classifyOs(asset: AssetRow): Exclude<OsFilter, 'all'> {
  const source = `${asset.os || ''} ${asset.assetType || ''}`.toLowerCase();

  if (source.includes('win')) {
    return 'windows';
  }

  if (source.includes('linux') || source.includes('ubuntu') || source.includes('debian') || source.includes('centos') || source.includes('rhel')) {
    return 'linux';
  }

  if (source.includes('mac') || source.includes('os x') || source.includes('darwin')) {
    return 'macos';
  }

  return 'other';
}

function getAssetIcon(assetType: string | null) {
  switch (String(assetType || '').toLowerCase()) {
    case 'server':
      return Server;
    case 'database':
      return Database;
    case 'network':
      return Network;
    case 'cloud':
      return Cloud;
    case 'container':
    case 'application':
      return Boxes;
    default:
      return Monitor;
  }
}

function formatRelativeTime(value: string | null) {
  if (!value) {
    return 'Unknown';
  }

  const timestamp = new Date(value).getTime();
  if (!Number.isFinite(timestamp)) {
    return 'Unknown';
  }

  const diffSeconds = Math.max(0, Math.round((Date.now() - timestamp) / 1000));
  if (diffSeconds < 90) {
    return 'Just now';
  }

  const diffMinutes = Math.round(diffSeconds / 60);
  if (diffMinutes < 60) {
    return `${diffMinutes}m ago`;
  }

  const diffHours = Math.round(diffMinutes / 60);
  if (diffHours < 24) {
    return `${diffHours}h ago`;
  }

  const diffDays = Math.round(diffHours / 24);
  if (diffDays < 7) {
    return `${diffDays}d ago`;
  }

  return new Date(value).toLocaleDateString();
}

function formatAbsoluteTime(value: string | null) {
  if (!value) {
    return 'Unavailable';
  }

  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) {
    return 'Unavailable';
  }

  return parsed.toLocaleString();
}

function getHealthAppearance(health: string | null) {
  switch (String(health || '').toLowerCase()) {
    case 'online':
    case 'active':
      return {
        label: 'Active',
        badgeClass: 'border-emerald-400/20 bg-emerald-500/10 text-emerald-200',
        dotClass: 'bg-emerald-400'
      };
    case 'offline':
      return {
        label: 'Offline',
        badgeClass: 'border-rose-400/20 bg-rose-500/10 text-rose-200',
        dotClass: 'bg-rose-400'
      };
    case 'compromised':
      return {
        label: 'Compromised',
        badgeClass: 'border-red-400/25 bg-red-500/10 text-red-200',
        dotClass: 'bg-red-400'
      };
    case 'maintenance':
      return {
        label: 'Maintenance',
        badgeClass: 'border-amber-400/20 bg-amber-500/10 text-amber-200',
        dotClass: 'bg-amber-400'
      };
    default:
      return {
        label: health || 'Unknown',
        badgeClass: 'border-slate-400/20 bg-slate-500/10 text-slate-300',
        dotClass: 'bg-slate-400'
      };
  }
}

function getCriticalityAppearance(criticality: string | null) {
  switch (String(criticality || '').toLowerCase()) {
    case 'critical':
      return 'border-red-400/20 bg-red-500/10 text-red-200';
    case 'high':
      return 'border-orange-400/20 bg-orange-500/10 text-orange-200';
    case 'medium':
      return 'border-amber-400/20 bg-amber-500/10 text-amber-200';
    case 'low':
      return 'border-cyan-400/20 bg-cyan-500/10 text-cyan-200';
    default:
      return 'border-slate-400/20 bg-slate-500/10 text-slate-300';
  }
}

function getRiskAppearance(score: number) {
  if (score >= 80) {
    return {
      textClass: 'text-red-300',
      barClass: 'bg-red-400',
      badgeClass: 'border-red-400/20 bg-red-500/10 text-red-200',
      label: 'Critical'
    };
  }

  if (score >= 50) {
    return {
      textClass: 'text-amber-300',
      barClass: 'bg-amber-400',
      badgeClass: 'border-amber-400/20 bg-amber-500/10 text-amber-200',
      label: 'Elevated'
    };
  }

  return {
    textClass: 'text-cyan-300',
    barClass: 'bg-cyan-400',
    badgeClass: 'border-cyan-400/20 bg-cyan-500/10 text-cyan-200',
    label: 'Stable'
  };
}

function csvValue(value: string | number | null | undefined) {
  const stringValue = String(value ?? '');
  if (/[",\n]/.test(stringValue)) {
    return `"${stringValue.replace(/"/g, '""')}"`;
  }

  return stringValue;
}

export default function AssetManagement({
  globalSearch = '',
  onGlobalSearchChange,
  onNavigate,
  onOpenDrawer
}: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [summary, setSummary] = useState<AssetSummary | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState('');
  const [refreshNonce, setRefreshNonce] = useState(0);
  const [criticalityFilter, setCriticalityFilter] = useState<CriticalityFilter>('all');
  const [healthFilter, setHealthFilter] = useState<HealthFilter>('all');
  const [osFilter, setOsFilter] = useState<OsFilter>('all');
  const [riskMin, setRiskMin] = useState('0');
  const [riskMax, setRiskMax] = useState('100');

  useEffect(() => {
    let cancelled = false;

    const loadAssets = async () => {
      setLoading(true);
      setLoadError('');

      try {
        const [assetsResponse, summaryResponse] = await Promise.all([
          api.getSocAssets() as Promise<SocEnvelope<Record<string, unknown>>>,
          fetch('/api/assets/summary')
            .then(async (response) => {
              if (!response.ok) {
                throw new Error('Summary unavailable');
              }

              return (await response.json()) as { success?: boolean; data?: AssetSummary };
            })
            .catch(() => ({ success: false, data: null as AssetSummary | null }))
        ]);

        if (cancelled) {
          return;
        }

        setPayload(assetsResponse);
        setSummary(summaryResponse.success ? summaryResponse.data || null : null);
      } catch (error) {
        if (cancelled) {
          return;
        }

        setLoadError(error instanceof Error ? error.message : 'Unable to load asset inventory');
        setPayload(null);
        setSummary(null);
      } finally {
        if (!cancelled) {
          setLoading(false);
        }
      }
    };

    void loadAssets();

    return () => {
      cancelled = true;
    };
  }, [refreshNonce]);

  useEffect(() => {
    const handleRefresh = () => setRefreshNonce((current) => current + 1);
    window.addEventListener('cybersoc-refresh', handleRefresh);

    return () => {
      window.removeEventListener('cybersoc-refresh', handleRefresh);
    };
  }, []);

  const data = (payload?.data || {}) as Record<string, unknown>;
  const assets = (Array.isArray(data.assets) ? data.assets : []) as AssetRow[];
  const searchTerm = globalSearch.trim().toLowerCase();
  const parsedRiskMin = riskMin === '' ? null : Number(riskMin);
  const parsedRiskMax = riskMax === '' ? null : Number(riskMax);

  const filteredAssets = assets.filter((asset) => {
    const normalizedRisk = clampRisk(asset.riskScore);
    const normalizedHealth = String(asset.health || '').toLowerCase();
    const normalizedCriticality = String(asset.criticality || '').toLowerCase();
    const normalizedOs = classifyOs(asset);
    const searchHaystack = [
      asset.hostname,
      asset.sourceIp,
      asset.assetType,
      asset.os,
      asset.owner,
      asset.location
    ]
      .filter(Boolean)
      .join(' ')
      .toLowerCase();

    if (searchTerm && !searchHaystack.includes(searchTerm)) {
      return false;
    }

    if (criticalityFilter !== 'all' && normalizedCriticality !== criticalityFilter) {
      return false;
    }

    if (healthFilter !== 'all' && normalizedHealth !== healthFilter) {
      return false;
    }

    if (osFilter !== 'all' && normalizedOs !== osFilter) {
      return false;
    }

    if (parsedRiskMin != null && Number.isFinite(parsedRiskMin) && normalizedRisk < parsedRiskMin) {
      return false;
    }

    if (parsedRiskMax != null && Number.isFinite(parsedRiskMax) && normalizedRisk > parsedRiskMax) {
      return false;
    }

    return true;
  });

  const onlineCount = summary?.online ?? assets.filter((asset) => String(asset.health || '').toLowerCase() === 'online').length;
  const totalCount = summary?.total ?? assets.length;
  const elevatedRiskCount = summary?.highRisk ?? assets.filter((asset) => clampRisk(asset.riskScore) >= 80).length;
  const vulnerableCount = summary?.vulnerable ?? assets.filter((asset) => asset.linkedVulnerabilities > 0).length;
  const staleCount = assets.filter((asset) => {
    if (!asset.lastSeen) {
      return true;
    }

    return Date.now() - new Date(asset.lastSeen).getTime() > 24 * 60 * 60 * 1000;
  }).length;
  const coveragePercent = totalCount ? Math.round((onlineCount / totalCount) * 100) : 0;

  const openAssetDrawer = (asset: AssetRow) => {
    const normalizedRisk = clampRisk(asset.riskScore);

    onOpenDrawer?.({
      kind: 'packet',
      title: asset.hostname || asset.sourceIp || asset.id,
      summary: 'Endpoint profile with telemetry health, exposure context, and linked operational pivots.',
      detail: `${asset.assetType || 'unknown'} • ${asset.os || 'unknown OS'} • ${asset.health || 'unknown health'}`,
      module: 'asset-management',
      context: {
        asset_id: asset.id,
        hostname: asset.hostname || 'Unknown',
        source_ip: asset.sourceIp || 'Unknown',
        asset_type: asset.assetType || 'Unknown',
        operating_system: asset.os || 'Unknown',
        location: asset.location || 'Unknown',
        owner: asset.owner || 'Unassigned',
        criticality: asset.criticality || 'Unknown',
        health: asset.health || 'Unknown',
        risk_score: normalizedRisk,
        active_alerts: asset.linkedAlerts,
        linked_vulnerabilities: asset.linkedVulnerabilities,
        events_24h: asset.events24h,
        onboarding_status: asset.onboardingStatus || 'unknown',
        last_seen: asset.lastSeen || 'Unknown'
      }
    });
  };

  const clearFilters = () => {
    setCriticalityFilter('all');
    setHealthFilter('all');
    setOsFilter('all');
    setRiskMin('0');
    setRiskMax('100');
    onGlobalSearchChange?.('');
  };

  const exportInventory = () => {
    const lines = [
      ['Hostname', 'IP Address', 'Type', 'OS', 'Owner', 'Criticality', 'Health', 'Risk Score', 'Active Alerts', 'Vulnerabilities', 'Events 24h', 'Last Seen'].join(','),
      ...filteredAssets.map((asset) =>
        [
          asset.hostname,
          asset.sourceIp,
          asset.assetType,
          asset.os,
          asset.owner,
          asset.criticality,
          asset.health,
          clampRisk(asset.riskScore),
          asset.linkedAlerts,
          asset.linkedVulnerabilities,
          asset.events24h,
          formatAbsoluteTime(asset.lastSeen)
        ]
          .map(csvValue)
          .join(',')
      )
    ];

    const blob = new Blob([lines.join('\n')], { type: 'text/csv;charset=utf-8' });
    const url = window.URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `cybersoc-endpoint-inventory-${new Date().toISOString().slice(0, 10)}.csv`;
    link.click();
    window.URL.revokeObjectURL(url);
  };

  return (
    <WorkspaceShell
      title="Asset Management"
      subtitle="Endpoint inventory, posture hygiene, and risk-prioritized telemetry coverage for managed assets."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness.eventFreshnessMinutes || null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          {payload?.freshness.status || 'loading'}
        </span>
        <span className="rounded-full border border-cyan-400/15 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">
          {filteredAssets.length} in scope
        </span>
        {searchTerm ? (
          <span className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-slate-950/40 px-3 py-1 text-xs text-slate-300">
            <Search className="h-3.5 w-3.5 text-slate-500" />
            Search: {globalSearch}
          </span>
        ) : null}
      </div>

      {loadError && !payload ? <ErrorState message={loadError} /> : null}

      <section
        className="overflow-hidden rounded-[2rem] border shadow-2xl"
        style={{
          background: 'linear-gradient(180deg, rgba(15, 23, 42, 0.95) 0%, rgba(2, 6, 23, 0.92) 100%)',
          borderColor: 'var(--theme-border)'
        }}
      >
        <header className="border-b p-5 sm:p-6" style={{ borderColor: 'var(--theme-border)' }}>
          <div className="flex flex-col gap-5">
            <div className="flex flex-wrap items-start justify-between gap-4">
              <div>
                <p className="text-[10px] font-black uppercase tracking-[0.35em] text-cyan-300">Endpoint Control Plane</p>
                <h3 className="mt-2 text-2xl font-black tracking-tight text-white sm:text-3xl">Enterprise Inventory Workspace</h3>
                <p className="mt-2 max-w-3xl text-sm leading-6 text-slate-400">
                  Extracted from the design’s main content container and rebuilt as a semantic inventory surface for live endpoint operations.
                </p>
              </div>
              <div className="grid min-w-[220px] gap-2 text-right">
                <div className="text-[10px] font-black uppercase tracking-[0.28em] text-slate-500">Coverage</div>
                <div className="text-3xl font-black text-white">{coveragePercent}%</div>
                <div className="text-xs text-slate-400">{onlineCount} of {totalCount} assets reporting within monitored scope.</div>
              </div>
            </div>

            <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
              {[
                { label: 'Endpoints Monitored', value: totalCount, detail: `${onlineCount} active now`, tone: 'text-white' },
                { label: 'Elevated Risk', value: elevatedRiskCount, detail: 'Risk score 80+', tone: 'text-red-300' },
                { label: 'Exposure Queue', value: vulnerableCount, detail: 'Assets with vulnerabilities', tone: 'text-amber-300' },
                { label: 'Telemetry Drift', value: summary?.baselineDrift ?? staleCount, detail: summary?.baselineDrift != null ? 'Baseline drift assets' : 'Stale endpoint reporting', tone: 'text-cyan-300' }
              ].map((item) => (
                <div key={item.label} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-4">
                  <div className="text-[10px] font-black uppercase tracking-[0.26em] text-slate-500">{item.label}</div>
                  <div className={`mt-3 text-3xl font-black tracking-tight ${item.tone}`}>{item.value}</div>
                  <div className="mt-2 text-xs text-slate-400">{item.detail}</div>
                </div>
              ))}
            </div>
          </div>
        </header>

        <form
          className="flex flex-wrap items-center gap-4 border-b px-5 py-4 sm:px-6"
          style={{ borderColor: 'var(--theme-border)', backgroundColor: 'rgba(15, 23, 42, 0.45)' }}
          onSubmit={(event) => event.preventDefault()}
        >
          <label className="flex items-center gap-2 text-sm text-slate-300">
            <span className="text-slate-500">Criticality</span>
            <select
              className="rounded-xl border bg-slate-950/70 px-3 py-2 text-sm text-white outline-none"
              style={{ borderColor: 'var(--theme-border)' }}
              value={criticalityFilter}
              onChange={(event) => setCriticalityFilter(event.target.value as CriticalityFilter)}
            >
              <option value="all">All tiers</option>
              <option value="critical">Critical</option>
              <option value="high">High</option>
              <option value="medium">Medium</option>
              <option value="low">Low</option>
            </select>
          </label>

          <div className="hidden h-6 w-px bg-white/10 lg:block" />

          <fieldset className="flex flex-wrap items-center gap-2">
            <legend className="sr-only">Operating system filter</legend>
            <span className="text-sm text-slate-500">Platform</span>
            <div className="flex overflow-hidden rounded-xl border border-white/10 bg-slate-950/70">
              {[
                { value: 'all', label: 'All' },
                { value: 'windows', label: 'Win' },
                { value: 'linux', label: 'Linux' },
                { value: 'macos', label: 'Mac' },
                { value: 'other', label: 'Other' }
              ].map((option) => (
                <button
                  key={option.value}
                  type="button"
                  className={`px-3 py-2 text-xs font-bold uppercase tracking-[0.16em] transition-colors ${osFilter === option.value ? 'text-slate-950' : 'text-slate-400 hover:text-white'}`}
                  style={{ backgroundColor: osFilter === option.value ? 'var(--theme-primary)' : 'transparent' }}
                  onClick={() => setOsFilter(option.value as OsFilter)}
                >
                  {option.label}
                </button>
              ))}
            </div>
          </fieldset>

          <div className="hidden h-6 w-px bg-white/10 lg:block" />

          <label className="flex items-center gap-2 text-sm text-slate-300">
            <span className="text-slate-500">Health</span>
            <select
              className="rounded-xl border bg-slate-950/70 px-3 py-2 text-sm text-white outline-none"
              style={{ borderColor: 'var(--theme-border)' }}
              value={healthFilter}
              onChange={(event) => setHealthFilter(event.target.value as HealthFilter)}
            >
              <option value="all">Any state</option>
              <option value="online">Online</option>
              <option value="offline">Offline</option>
              <option value="compromised">Compromised</option>
              <option value="maintenance">Maintenance</option>
            </select>
          </label>

          <div className="hidden h-6 w-px bg-white/10 lg:block" />

          <fieldset className="flex items-center gap-2">
            <legend className="sr-only">Risk score range</legend>
            <span className="text-sm text-slate-500">Risk</span>
            <input
              className="w-20 rounded-xl border bg-slate-950/70 px-3 py-2 text-center text-sm text-white outline-none"
              style={{ borderColor: 'var(--theme-border)' }}
              type="number"
              min="0"
              max="100"
              value={riskMin}
              onChange={(event) => setRiskMin(event.target.value)}
            />
            <span className="text-slate-500">to</span>
            <input
              className="w-20 rounded-xl border bg-slate-950/70 px-3 py-2 text-center text-sm text-white outline-none"
              style={{ borderColor: 'var(--theme-border)' }}
              type="number"
              min="0"
              max="100"
              value={riskMax}
              onChange={(event) => setRiskMax(event.target.value)}
            />
          </fieldset>

          <div className="ml-auto flex flex-wrap gap-2">
            <button
              type="button"
              className="rounded-xl border border-white/10 bg-slate-950/50 px-4 py-2 text-xs font-bold uppercase tracking-[0.18em] text-slate-300 transition-colors hover:bg-white/5 hover:text-white"
              onClick={clearFilters}
            >
              Clear Filters
            </button>
            <button
              type="button"
              className="rounded-xl px-4 py-2 text-xs font-black uppercase tracking-[0.18em] text-slate-950 shadow-[0_0_24px_rgba(34,211,238,0.18)] transition-transform hover:scale-[1.01]"
              style={{ backgroundColor: 'var(--theme-primary)' }}
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'command',
                  title: 'Deploy endpoint agent',
                  summary: 'Initiate onboarding, policy assignment, and telemetry validation for a new managed asset.',
                  detail: 'Asset Management • onboarding runbook',
                  module: 'asset-management',
                  context: {
                    recommended_module: 'assets',
                    follow_up: 'Use the discovery and onboarding workflow to provision agent coverage.'
                  }
                })
              }
            >
              Deploy Agent
            </button>
          </div>
        </form>

        <section aria-label="Endpoint inventory">
          <div className="flex flex-wrap items-center justify-between gap-4 px-5 py-5 sm:px-6">
            <div>
              <h4 className="text-xl font-bold text-white">Endpoint Inventory</h4>
              <p className="mt-1 text-sm text-slate-400">
                {loading ? 'Refreshing endpoint telemetry...' : `${filteredAssets.length} assets matched against the current operational filters.`}
              </p>
            </div>
            <div className="flex items-center gap-2">
              <button
                type="button"
                className="inline-flex items-center gap-2 rounded-xl border border-white/10 bg-slate-950/50 px-3 py-2 text-xs font-bold uppercase tracking-[0.16em] text-slate-300 transition-colors hover:bg-white/5 hover:text-white"
                onClick={() => setRefreshNonce((current) => current + 1)}
              >
                <RefreshCw className="h-3.5 w-3.5" />
                Refresh
              </button>
              <button
                type="button"
                className="inline-flex items-center gap-2 rounded-xl border border-white/10 bg-slate-950/50 px-3 py-2 text-xs font-bold uppercase tracking-[0.16em] text-slate-300 transition-colors hover:bg-white/5 hover:text-white"
                onClick={exportInventory}
                disabled={!filteredAssets.length}
              >
                <Download className="h-3.5 w-3.5" />
                Export
              </button>
            </div>
          </div>

          {!loading && !assets.length ? <div className="px-5 pb-6 sm:px-6"><EmptyState title="No assets available" detail="The SOC asset inventory has not returned any endpoint records yet." /></div> : null}

          {!loading && assets.length && !filteredAssets.length ? (
            <div className="px-5 pb-6 sm:px-6">
              <EmptyState title="No assets match the current filters" detail="Relax the operating system, health, risk, or global search criteria to restore inventory rows." />
            </div>
          ) : null}

          {assets.length ? (
            <div className="overflow-auto px-5 pb-6 sm:px-6 custom-scrollbar">
              <div className="overflow-hidden rounded-[1.5rem] border border-white/10 bg-[#0b1220]">
                <table className="min-w-[1100px] w-full border-collapse text-left">
                  <thead className="sticky top-0 z-10 bg-slate-900/95 backdrop-blur-sm">
                    <tr className="border-b border-white/10 text-[11px] uppercase tracking-[0.2em] text-slate-500">
                      <th className="px-4 py-3 font-black">Endpoint</th>
                      <th className="px-4 py-3 font-black">Address</th>
                      <th className="px-4 py-3 font-black">Health</th>
                      <th className="px-4 py-3 font-black">Risk</th>
                      <th className="px-4 py-3 font-black">Exposure</th>
                      <th className="px-4 py-3 font-black">Owner</th>
                      <th className="px-4 py-3 font-black">Last Seen</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-white/5 text-sm text-slate-200">
                    {filteredAssets.map((asset) => {
                      const AssetIcon = getAssetIcon(asset.assetType);
                      const normalizedRisk = clampRisk(asset.riskScore);
                      const health = getHealthAppearance(asset.health);
                      const criticality = getCriticalityAppearance(asset.criticality);
                      const risk = getRiskAppearance(normalizedRisk);

                      return (
                        <tr
                          key={asset.id}
                          className="cursor-pointer transition-colors hover:bg-white/[0.03]"
                          role="button"
                          tabIndex={0}
                          aria-label={`Open details for ${asset.hostname || asset.sourceIp || asset.id}`}
                          onClick={() => openAssetDrawer(asset)}
                          onKeyDown={(event) => {
                            if (event.key === 'Enter' || event.key === ' ') {
                              event.preventDefault();
                              openAssetDrawer(asset);
                            }
                          }}
                        >
                          <td className="px-4 py-3">
                            <div className="flex items-start gap-3">
                              <div className="mt-0.5 rounded-xl border border-white/10 bg-slate-950/70 p-2 text-slate-300">
                                <AssetIcon className="h-4 w-4" />
                              </div>
                              <div className="min-w-0">
                                <div className="font-semibold text-white">{asset.hostname || 'Unknown endpoint'}</div>
                                <div className="mt-1 flex flex-wrap items-center gap-2 text-xs text-slate-500">
                                  <span>{asset.assetType || 'Unknown type'}</span>
                                  <span className="text-slate-700">/</span>
                                  <span>{asset.os || 'Unknown OS'}</span>
                                  {asset.location ? (
                                    <>
                                      <span className="text-slate-700">/</span>
                                      <span>{asset.location}</span>
                                    </>
                                  ) : null}
                                </div>
                              </div>
                            </div>
                          </td>
                          <td className="px-4 py-3">
                            <div className="font-mono text-xs text-slate-300">{asset.sourceIp || 'Unavailable'}</div>
                            <div className={`mt-2 inline-flex rounded-full border px-2 py-1 text-[10px] font-bold uppercase tracking-[0.18em] ${criticality}`}>
                              {asset.criticality || 'unknown'}
                            </div>
                          </td>
                          <td className="px-4 py-3">
                            <div className={`inline-flex items-center gap-2 rounded-full border px-2.5 py-1 text-xs font-medium ${health.badgeClass}`}>
                              <span className={`h-1.5 w-1.5 rounded-full ${health.dotClass}`} />
                              {health.label}
                            </div>
                            <div className="mt-2 text-xs text-slate-500">{asset.onboardingStatus || 'unknown'} onboarding</div>
                          </td>
                          <td className="px-4 py-3">
                            <div className="flex items-center gap-3">
                              <div className="h-2 w-24 overflow-hidden rounded-full bg-slate-800">
                                <div className={`h-full rounded-full ${risk.barClass}`} style={{ width: `${normalizedRisk}%` }} />
                              </div>
                              <div className={`text-xs font-bold ${risk.textClass}`}>{normalizedRisk}</div>
                            </div>
                            <div className={`mt-2 inline-flex rounded-full border px-2 py-1 text-[10px] font-bold uppercase tracking-[0.18em] ${risk.badgeClass}`}>
                              {risk.label}
                            </div>
                          </td>
                          <td className="px-4 py-3">
                            <div className="flex items-center gap-2 text-sm text-white">
                              <AlertTriangle className="h-4 w-4 text-red-300" />
                              <span>{asset.linkedAlerts}</span>
                              <span className="text-xs text-slate-500">alerts</span>
                            </div>
                            <div className="mt-2 flex items-center gap-2 text-sm text-slate-300">
                              <ShieldCheck className="h-4 w-4 text-amber-300" />
                              <span>{asset.linkedVulnerabilities}</span>
                              <span className="text-xs text-slate-500">vulnerabilities</span>
                            </div>
                          </td>
                          <td className="px-4 py-3">
                            <div className="text-sm text-white">{asset.owner || 'Unassigned'}</div>
                            <div className="mt-2 text-xs text-slate-500">{asset.events24h} events in 24h</div>
                          </td>
                          <td className="px-4 py-3">
                            <div className="text-sm text-white">{formatRelativeTime(asset.lastSeen)}</div>
                            <div className="mt-2 text-xs text-slate-500">{formatAbsoluteTime(asset.lastSeen)}</div>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          ) : null}
        </section>
      </section>

      <div className="grid gap-4 xl:grid-cols-[1.25fr_0.75fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="text-[10px] font-black uppercase tracking-[0.26em] text-slate-500">Operations Notes</div>
          <h4 className="mt-3 text-lg font-semibold text-white">Analyst handling model</h4>
          <p className="mt-2 text-sm leading-6 text-slate-400">
            Select any endpoint row to open the right-side context pane. The shell automatically enriches the drawer with linked alerts, incidents, vulnerability context, and Wazuh detail for the chosen asset.
          </p>
        </section>

        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="text-[10px] font-black uppercase tracking-[0.26em] text-slate-500">Next Pivot</div>
          <h4 className="mt-3 text-lg font-semibold text-white">Recommended follow-through</h4>
          <div className="mt-4 flex flex-wrap gap-2">
            <button
              type="button"
              className="rounded-xl border border-white/10 bg-slate-950/40 px-3 py-2 text-xs font-bold uppercase tracking-[0.16em] text-slate-300 transition-colors hover:bg-white/5 hover:text-white"
              onClick={() => onNavigate?.('wazuh-endpoint-visibility')}
            >
              Open Wazuh Endpoint
            </button>
            <button
              type="button"
              className="rounded-xl border border-white/10 bg-slate-950/40 px-3 py-2 text-xs font-bold uppercase tracking-[0.16em] text-slate-300 transition-colors hover:bg-white/5 hover:text-white"
              onClick={() => onNavigate?.('vulnerability-exposure')}
            >
              Open Vulnerability Exposure
            </button>
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
