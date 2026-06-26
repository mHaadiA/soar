import { useEffect, useState } from 'react';
import { Search, Shield, Globe, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import type { ThreatIntelligence, ShellProps } from '../../types';

function confidenceColor(confidence: number) {
  if (confidence >= 80) return 'bg-soc-red';
  if (confidence >= 60) return 'bg-soc-amber';
  return 'bg-soc-blue';
}

function SeverityBadge({ severity }: { severity: string }) {
  const cls = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return (
    <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>
      {severity}
    </span>
  );
}

export default function ThreatIntel({ onOpenDrawer, onNavigate }: ShellProps) {
  const [intel, setIntel] = useState<ThreatIntelligence[]>([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');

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

  const filtered = query
    ? intel.filter((i) =>
        i.ioc.toLowerCase().includes(query.toLowerCase()) ||
        i.type.toLowerCase().includes(query.toLowerCase()) ||
        i.campaign.toLowerCase().includes(query.toLowerCase())
      )
    : intel;

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Threat Intelligence</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Centralized IOC tracking, campaign attribution, and high-confidence indicator review.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-3 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
          onClick={() => onNavigate?.('reports')}
        >
          <ChevronRight className="h-3.5 w-3.5" /> Reports
        </button>
      </div>

      {/* IOC search hero */}
      <div className={`${card} p-4`}>
        <div className="relative">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-soc-border-light" />
          <input
            type="text"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search IOCs, IP addresses, domains, hashes…"
            className="h-10 w-full rounded-lg border border-soc-border bg-soc-surface pl-10 pr-4 text-sm text-soc-text outline-none transition placeholder:text-soc-border-light focus:border-soc-blue/60"
          />
        </div>
      </div>

      {/* KPI stats */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Active IOCs', value: intel.length, icon: Search, accent: 'text-soc-blue' },
          { label: 'High Confidence', value: intel.filter((i) => i.confidence > 80).length, icon: Shield, accent: 'text-emerald-400' },
          { label: 'Critical Severity', value: intel.filter((i) => i.severity === 'critical').length, icon: Globe, accent: 'text-soc-red' },
          { label: 'Campaigns', value: new Set(intel.map((i) => i.campaign)).size, icon: Shield, accent: 'text-soc-amber' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <button
              key={stat.label}
              className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`}
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: 'IOC corpus detail.', detail: 'Review current indicators.', module: 'threat-intel' })}
            >
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </button>
          );
        })}
      </div>

      {/* Main grid: IOC table + actions */}
      <div className="grid gap-4 xl:grid-cols-[1.2fr_0.8fr]">
        {/* IOC table */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Indicators of Compromise</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click any row to inspect lineage and campaign context</div>
            </div>
            <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim">{filtered.length} IOCs</span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['Indicator', 'Type', 'Severity', 'Confidence', 'Source', 'Campaign'].map((h) => (
                    <th key={h} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-sm text-soc-border-light">Loading threat intelligence…</td>
                  </tr>
                ) : filtered.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-sm text-soc-border-light">
                      {query ? 'No IOCs match your search.' : 'No threat intelligence data available.'}
                    </td>
                  </tr>
                ) : (
                  filtered.map((item) => (
                    <tr
                      key={item.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: item.ioc, summary: 'IOC details.', detail: `${item.type} · ${item.severity} · ${item.campaign}`, module: 'threat-intel' })}
                    >
                      <td className="px-4 py-2">
                        <span className="font-soc-mono text-xs text-soc-text">{item.ioc}</span>
                      </td>
                      <td className="px-4 py-2 text-sm capitalize text-soc-text-dim">{item.type}</td>
                      <td className="px-4 py-2">
                        <SeverityBadge severity={item.severity} />
                      </td>
                      <td className="px-4 py-2">
                        <div className="flex items-center gap-2">
                          <div className="h-1.5 w-16 overflow-hidden rounded-full bg-soc-border/40">
                            <div className={`h-full rounded-full ${confidenceColor(item.confidence)}`} style={{ width: `${item.confidence}%` }} />
                          </div>
                          <span className="text-xs text-soc-text-dim">{item.confidence}%</span>
                        </div>
                      </td>
                      <td className="px-4 py-2 text-sm text-soc-text-dim">{item.source}</td>
                      <td className="px-4 py-2">
                        <span className="text-xs text-soc-blue">{item.campaign}</span>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Feed cards + quick actions */}
        <div className="space-y-3">
          {/* Feed status */}
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Intelligence Feeds</div>
            <div className="space-y-2">
              {[
                { name: 'MISP', status: 'active', count: Math.floor(intel.length * 0.4) },
                { name: 'AlienVault OTX', status: 'active', count: Math.floor(intel.length * 0.35) },
                { name: 'STIX/TAXII', status: intel.length > 0 ? 'active' : 'inactive', count: Math.floor(intel.length * 0.25) }
              ].map((feed) => (
                <div key={feed.name} className="flex items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 py-2">
                  <div className="flex items-center gap-2">
                    <span className={`h-2 w-2 rounded-full ${feed.status === 'active' ? 'bg-emerald-400' : 'bg-soc-border-light'}`} />
                    <span className="text-sm font-medium text-soc-text">{feed.name}</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="font-soc-mono text-xs text-soc-text-dim">{feed.count} IOCs</span>
                    <span className={`rounded border px-1.5 py-0.5 text-[10px] font-semibold uppercase ${feed.status === 'active' ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400' : 'border-soc-border bg-soc-container text-soc-border-light'}`}>
                      {feed.status}
                    </span>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Quick actions */}
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Discovery & Actions</div>
            <div className="space-y-1.5">
              {[
                { label: 'Asset inventory', action: () => onNavigate?.('assets') },
                { label: 'Integrations', action: () => onNavigate?.('integrations') },
                { label: 'Generate report', action: () => onNavigate?.('reports') },
                { label: 'Settings', action: () => onNavigate?.('settings') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex h-10 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={item.action}
                >
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
