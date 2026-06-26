import { useEffect, useState } from 'react';
import { ExternalLink, RefreshCw, Shield, Activity, Server, AlertTriangle } from 'lucide-react';

type WazuhConsoleResponse = {
  success: boolean;
  generatedAt?: string;
  freshness?: {
    status?: string;
    warnings?: string[];
  };
  data?: {
    title?: string;
    url?: string;
    capabilities?: string[];
    cyberSocRole?: string[];
    integrations?: Array<Record<string, unknown>>;
    warnings?: string[];
  };
};

function statusClass(status?: string) {
  switch ((status || '').toLowerCase()) {
    case 'fresh':
    case 'healthy':
    case 'configured':
      return 'border-emerald-400/30 bg-emerald-400/10 text-emerald-200';
    case 'watch':
    case 'partial':
      return 'border-amber-400/30 bg-amber-400/10 text-amber-200';
    case 'error':
      return 'border-red-400/30 bg-red-400/10 text-red-200';
    default:
      return 'border-slate-500/30 bg-slate-500/10 text-slate-300';
  }
}

export default function WazuhConsole() {
  const [payload, setPayload] = useState<WazuhConsoleResponse | null>(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);

  async function load() {
    setLoading(true);
    setError('');

    try {
      const response = await fetch('/api/soc/wazuh-console', {
        credentials: 'include',
        headers: { Accept: 'application/json' },
      });

      const json = (await response.json()) as WazuhConsoleResponse;

      if (!response.ok || !json.success) {
        throw new Error('Wazuh console metadata endpoint failed.');
      }

      setPayload(json);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load Wazuh console metadata.');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, []);

  const data = payload?.data || {};
  const url = data.url || 'https://10.50.35.186:5601';

  return (
    <main className="min-h-screen bg-slate-950 px-6 py-6 text-slate-100">
      <section className="rounded-3xl border border-cyan-400/20 bg-gradient-to-br from-slate-900 via-slate-950 to-cyan-950/30 p-6 shadow-2xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-xs uppercase tracking-[0.3em] text-cyan-300">CyberSOC Analyst Console</p>
            <h1 className="mt-2 text-3xl font-bold text-white">Wazuh Dashboard Integration</h1>
            <p className="mt-2 max-w-4xl text-sm text-slate-400">
              Use Wazuh Dashboard as the primary analyst console for agents, alerts, vulnerability detection,
              SCA, FIM, rules, decoders, and log analysis. CyberSOC remains the command portal for incidents,
              approvals, CERT/GRC, executive reporting, and evidence.
            </p>
          </div>

          <div className="flex flex-wrap gap-2">
            <button
              onClick={() => void load()}
              className="inline-flex items-center gap-2 rounded-xl border border-white/10 bg-slate-900 px-4 py-2 text-sm text-slate-200"
            >
              <RefreshCw className="h-4 w-4" />
              Refresh
            </button>

            <a
              href={url}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950"
            >
              <ExternalLink className="h-4 w-4" />
              Open Wazuh Dashboard
            </a>
          </div>
        </div>

        <div className="mt-5 flex flex-wrap gap-2 text-xs">
          <span className={`rounded-full border px-3 py-1 ${statusClass(payload?.freshness?.status)}`}>
            Freshness: {payload?.freshness?.status || 'unknown'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Generated: {payload?.generatedAt || '-'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Console URL: {url}
          </span>
        </div>

        {loading ? (
          <div className="mt-8 rounded-2xl border border-white/10 bg-slate-900/70 p-6 text-slate-300">
            Loading Wazuh console metadata...
          </div>
        ) : error ? (
          <div className="mt-8 rounded-2xl border border-red-400/30 bg-red-500/10 p-6 text-red-200">
            {error}
          </div>
        ) : (
          <>
            <div className="mt-6 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Shield className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">Analyst Telemetry Console</div>
                <p className="mt-2 text-sm text-slate-400">Wazuh-native alerts, agents, vulnerabilities, FIM, SCA, rules, and decoders.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Activity className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">CyberSOC Command Layer</div>
                <p className="mt-2 text-sm text-slate-400">Incidents, SOAR approval, CERT/GRC, executive dashboards, and evidence.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Server className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">No Dashboard Fork</div>
                <p className="mt-2 text-sm text-slate-400">Use Wazuh configuration, branding, dashboards, and drill-down links instead of forking.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <AlertTriangle className="h-5 w-5 text-amber-300" />
                <div className="mt-3 text-lg font-bold text-white">Truthful Integration</div>
                <p className="mt-2 text-sm text-slate-400">Missing credentials or unreachable services must be shown as partial/not configured.</p>
              </div>
            </div>

            <div className="mt-6 grid gap-5 xl:grid-cols-2">
              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-xl font-bold text-white">Wazuh Dashboard Responsibilities</h2>
                <div className="mt-4 grid gap-2">
                  {(data.capabilities || []).map((item) => (
                    <div key={item} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm text-slate-200">
                      {item}
                    </div>
                  ))}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-xl font-bold text-white">CyberSOC Responsibilities</h2>
                <div className="mt-4 grid gap-2">
                  {(data.cyberSocRole || []).map((item) => (
                    <div key={item} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm text-slate-200">
                      {item}
                    </div>
                  ))}
                </div>
              </section>
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-xl font-bold text-white">Integration Status</h2>
              <div className="mt-4 grid gap-3 md:grid-cols-2 xl:grid-cols-3">
                {(data.integrations || []).map((row, index) => (
                  <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-4">
                    <div className="font-semibold text-cyan-200">{String(row.integration_name || row.integration_id || '-')}</div>
                    <div className="mt-2 flex flex-wrap gap-2 text-xs">
                      <span className={`rounded-full border px-2 py-1 ${statusClass(String(row.status || 'unknown'))}`}>
                        {String(row.status || 'unknown')}
                      </span>
                      <span className={`rounded-full border px-2 py-1 ${statusClass(String(row.health_state || 'unknown'))}`}>
                        {String(row.health_state || 'unknown')}
                      </span>
                    </div>
                    {row.warning ? <p className="mt-3 text-xs text-amber-200">{String(row.warning)}</p> : null}
                  </div>
                ))}
              </div>
            </section>

            {(payload?.freshness?.warnings || []).length ? (
              <section className="mt-6 rounded-2xl border border-amber-400/30 bg-amber-500/10 p-5">
                <h2 className="text-lg font-bold text-amber-100">Warnings</h2>
                <div className="mt-3 space-y-2 text-sm text-amber-100">
                  {(payload?.freshness?.warnings || []).map((warning) => (
                    <div key={warning}>{warning}</div>
                  ))}
                </div>
              </section>
            ) : null}
          </>
        )}
      </section>
    </main>
  );
}
