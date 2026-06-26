import { useEffect, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  Boxes,
  Database,
  GitBranch,
  Network,
  RefreshCw,
  ShieldCheck,
  Workflow,
} from 'lucide-react';

type Freshness = {
  status?: string;
  lastEventAt?: string | null;
  warnings?: string[];
};

type DigitalTwinNode = {
  id: string;
  label: string;
  type: string;
  status: string;
  count: number;
};

type DigitalTwinData = {
  kpi?: Record<string, unknown>;
  summary?: Record<string, unknown>;
  nodes?: DigitalTwinNode[];
  edges?: { id: string; source: string; target: string; label?: string }[];
  sources?: Record<string, unknown>[];
  assets?: Record<string, unknown>[];
  parserQuality?: Record<string, unknown>[];
  integrations?: Record<string, unknown>[];
  recommendations?: string[];
};

type DigitalTwinResponse = {
  success?: boolean;
  status?: string;
  generatedAt: string;
  generated_at?: string;
  freshness?: Freshness;
  sourceViews?: string[];
  sourceServices?: string[];
  data?: DigitalTwinData;
  error?: string;
};

function statusClass(status?: string) {
  switch ((status || '').toLowerCase()) {
    case 'fresh':
    case 'healthy':
    case 'configured':
      return 'border-emerald-400/30 bg-emerald-400/10 text-emerald-200';
    case 'watch':
    case 'partial':
    case 'approval_required':
      return 'border-amber-400/30 bg-amber-400/10 text-amber-200';
    case 'error':
    case 'critical':
      return 'border-red-400/30 bg-red-400/10 text-red-200';
    case 'missing':
    case 'empty':
    case 'not_configured':
    default:
      return 'border-slate-500/30 bg-slate-500/10 text-slate-300';
  }
}

function asText(value: unknown) {
  if (value === null || value === undefined || value === '') return '-';
  if (typeof value === 'object') return JSON.stringify(value);
  return String(value);
}

function KpiCard({
  label,
  value,
  icon: Icon,
}: {
  label: string;
  value: unknown;
  icon: typeof Activity;
}) {
  return (
    <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4 shadow-lg">
      <div className="flex items-center justify-between">
        <p className="text-xs uppercase tracking-[0.18em] text-slate-500">{label}</p>
        <Icon className="h-4 w-4 text-cyan-300" />
      </div>
      <div className="mt-3 text-2xl font-bold text-white">{asText(value)}</div>
    </div>
  );
}

export default function DigitalTwin() {
  const [payload, setPayload] = useState<DigitalTwinResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  async function load() {
    setLoading(true);
    setError('');

    try {
      const response = await fetch('/api/soc/digital-twin', {
        headers: { Accept: 'application/json' },
        credentials: 'include',
      });

      const json = (await response.json()) as DigitalTwinResponse;

      if (!response.ok || json.success === false || json.status === 'error') {
        throw new Error(json.error || `Digital Twin API returned ${json.status || `HTTP ${response.status}`}`);
      }

      setPayload(json);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Digital Twin failed to load');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, []);

  async function refreshIntegrations() {
    setLoading(true);
    setError('');
    try {
      const response = await fetch('/api/soc/admin/register-integrations', {
        method: 'POST',
        headers: { Accept: 'application/json' },
        credentials: 'include',
      });
      const json = await response.json().catch(() => ({}));
      if (!response.ok || json.success === false || json.status === 'error') {
        throw new Error(json.error || `Integration refresh returned ${json.status || `HTTP ${response.status}`}`);
      }
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Integration refresh failed');
      setLoading(false);
    }
  }

  const data = payload?.data || {};
  const summary = data.summary || data.kpi || {};
  const nodes = data.nodes || [];
  const sources = data.sources || [];
  const assets = data.assets || [];
  const integrations = data.integrations || [];
  const recommendations = data.recommendations || [];
  const freshness = payload?.freshness || {};

  return (
    <main className="min-h-screen bg-slate-950 px-6 py-6 text-slate-100">
      <section className="rounded-3xl border border-cyan-400/20 bg-gradient-to-br from-slate-900 via-slate-950 to-cyan-950/30 p-6 shadow-2xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-xs uppercase tracking-[0.3em] text-cyan-300">CyberSOC Digital Twin</p>
            <h1 className="mt-2 text-3xl font-bold text-white">Operational Lifecycle Twin</h1>
            <p className="mt-2 max-w-4xl text-sm text-slate-400">
              Real-time model of telemetry collection, parsing, enrichment, detection, alerting, triage, case handling,
              incident response, and improvement loop. No fake topology or map data is displayed.
            </p>
          </div>

          <button
            onClick={() => void load()}
            className="inline-flex items-center gap-2 rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950"
          >
            <RefreshCw className="h-4 w-4" />
            Refresh
          </button>
          <button
            onClick={() => void refreshIntegrations()}
            className="inline-flex items-center gap-2 rounded-xl border border-cyan-400/40 bg-cyan-400/10 px-4 py-2 text-sm font-bold text-cyan-100"
          >
            <GitBranch className="h-4 w-4" />
            Register / Refresh Integrations
          </button>
        </div>

        <div className="mt-5 flex flex-wrap gap-2 text-xs">
          <span className={`rounded-full border px-3 py-1 ${statusClass(freshness.status)}`}>
            Freshness: {freshness.status || 'unknown'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Generated: {payload?.generatedAt || payload?.generated_at || '-'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Last event: {freshness.lastEventAt || 'none'}
          </span>
        </div>

        {loading ? (
          <div className="mt-8 rounded-2xl border border-white/10 bg-slate-900/70 p-6 text-slate-300">
            Loading Digital Twin...
          </div>
        ) : error ? (
          <div className="mt-8 rounded-2xl border border-red-400/30 bg-red-500/10 p-6 text-red-200">
            {error}
          </div>
        ) : (
          <>
            <div className="mt-6 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              <KpiCard label="Events 24h" value={summary.events24h ?? summary.events_24h} icon={Activity} />
              <KpiCard label="Alerts 24h" value={summary.alerts24h ?? summary.alerts_24h} icon={AlertTriangle} />
              <KpiCard label="Open Incidents" value={summary.openIncidents ?? summary.open_incidents} icon={ShieldCheck} />
              <KpiCard label="Telemetry Sources" value={summary.sources ?? summary.telemetry_sources} icon={Network} />
              <KpiCard label="Assets Modeled" value={summary.assets ?? summary.assets_modeled} icon={Boxes} />
              <KpiCard label="Integrations" value={summary.integrations} icon={GitBranch} />
              <KpiCard label="Source Views" value={summary.source_views ?? (payload?.sourceViews || []).length} icon={Database} />
              <KpiCard label="Twin Mode" value={freshness.status || 'partial'} icon={Workflow} />
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <div className="mb-4 flex items-center justify-between">
                <div>
                  <h2 className="text-xl font-bold text-white">SOC Lifecycle Flow</h2>
                  <p className="text-sm text-slate-400">
                    Telemetry to lessons learned. Counts and statuses are based on real available data.
                  </p>
                </div>
              </div>

              <div className="grid gap-3 lg:grid-cols-4">
                {nodes.map((node, index) => (
                  <div
                    key={node.id}
                    className="relative rounded-2xl border border-white/10 bg-slate-950/60 p-4"
                  >
                    <div className="flex items-center justify-between gap-3">
                      <div className="flex h-8 w-8 items-center justify-center rounded-full bg-cyan-400/15 text-sm font-bold text-cyan-200">
                        {index + 1}
                      </div>
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase ${statusClass(node.status)}`}>
                        {node.status}
                      </span>
                    </div>
                    <div className="mt-4 text-base font-semibold text-white">{node.label}</div>
                    <div className="mt-2 text-xs text-slate-400">Count / evidence: {node.count}</div>
                  </div>
                ))}
              </div>
            </section>

            <div className="mt-6 grid gap-5 xl:grid-cols-3">
              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Telemetry Sources</h2>
                <p className="mb-4 text-sm text-slate-400">Top sources from ingestion health.</p>
                <div className="space-y-2">
                  {sources.length ? sources.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="font-semibold text-cyan-200">{asText(row.source_name || row.source || row.name)}</div>
                      <div className="mt-1 text-xs text-slate-400">
                        Type: {asText(row.source_type)} | Events 24h: {asText(row.events_24h)} | Health: {asText(row.health_status)}
                      </div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      No source health data available. Verify log source register and ingestion health view.
                    </div>
                  )}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Asset Intelligence</h2>
                <p className="mb-4 text-sm text-slate-400">Assets connected to the operational twin.</p>
                <div className="space-y-2">
                  {assets.length ? assets.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="font-semibold text-cyan-200">{asText(row.asset_name || row.name)}</div>
                      <div className="mt-1 text-xs text-slate-400">
                        IP: {asText(row.ip)} | Type: {asText(row.asset_type)} | Criticality: {asText(row.criticality)}
                      </div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      No asset inventory data available. Verify Asset Management setup.
                    </div>
                  )}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Integration Truthfulness</h2>
                <p className="mb-4 text-sm text-slate-400">Configured, partial, and not-configured integrations.</p>
                <div className="space-y-2">
                  {integrations.length ? integrations.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-semibold text-cyan-200">{asText(row.integration_name || row.name || row.id)}</span>
                        <span className={`rounded-full border px-2 py-1 text-[10px] uppercase ${statusClass(String(row.status || row.health))}`}>
                          {asText(row.status || row.health)}
                        </span>
                      </div>
                      <div className="mt-1 text-xs text-slate-400">{asText(row.warning || row.reason || row.remediation || row.endpoint)}</div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      Integration registry not available. Run POST /api/soc/admin/register-integrations.
                    </div>
                  )}
                </div>
              </section>
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-lg font-bold text-white">Recommended Actions</h2>
              <div className="mt-3 grid gap-2">
                {recommendations.length ? recommendations.map((item, index) => (
                  <div key={index} className="rounded-xl border border-cyan-400/20 bg-cyan-400/10 p-3 text-sm text-cyan-100">
                    {item}
                  </div>
                )) : (
                  <div className="rounded-xl border border-emerald-400/20 bg-emerald-400/10 p-3 text-sm text-emerald-100">
                    No critical Digital Twin recommendations at this time.
                  </div>
                )}
              </div>
            </section>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-lg font-bold text-white">Source / Freshness Evidence</h2>
              <div className="mt-3 flex flex-wrap gap-2 text-xs">
                {(payload?.sourceViews || []).map((view) => (
                  <span key={view} className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
                    {view}
                  </span>
                ))}
              </div>
              {(freshness.warnings || []).length ? (
                <div className="mt-4 space-y-2">
                  {(freshness.warnings || []).map((warning, index) => (
                    <div key={index} className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      {warning}
                    </div>
                  ))}
                </div>
              ) : null}
            </section>
          </>
        )}
      </section>
    </main>
  );
}
