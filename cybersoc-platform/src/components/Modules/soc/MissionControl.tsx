import { useEffect, useMemo, useState } from 'react';
import { CheckCircle2, Database, ExternalLink, Radar, ShieldAlert, Wrench } from 'lucide-react';
import { api } from '../../../services/api';
import type { ModuleId, ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import SourceProvenance from '../../Soc/SourceProvenance';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type MissionAction = {
  label: string;
  target: ModuleId;
  count: number;
};

type SourceWarning = {
  id: string;
  name: string;
  status: string;
  vendor: string;
  updatedAt: string | null;
};

const kpiTargets: Array<{ key: string; label: string; target: ModuleId }> = [
  { key: 'activeThreats', label: 'Active Threats', target: 'alerts' },
  { key: 'criticalHighAlerts', label: 'Critical / High Alerts', target: 'alert-lifecycle' },
  { key: 'openIncidents', label: 'Open Incidents', target: 'incidents' },
  { key: 'connectedIntegrations', label: 'Sources', target: 'log-sources' },
  { key: 'dataQualityScore', label: 'Data Quality', target: 'data-quality' },
  { key: 'detectionQaScore', label: 'Detection QA', target: 'detection-qa' },
  { key: 'staleSources', label: 'Wazuh / Source Warnings', target: 'wazuh-endpoint-visibility' },
  { key: 'compliancePercent', label: 'Compliance', target: 'compliance-center' },
];

export default function MissionControl({ onNavigate, onOpenDrawer }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);

  useEffect(() => {
    void api.getSocMissionSummary()
      .then((response) => setPayload(response as SocEnvelope<Record<string, unknown>>))
      .catch(() => setPayload(null));
  }, []);

  const data = useMemo(() => (payload?.data || {}) as Record<string, unknown>, [payload]);
  const kpis = useMemo(
    () => (data.kpis && typeof data.kpis === 'object' ? data.kpis : {}) as Record<string, unknown>,
    [data]
  );
  const missionStatus = useMemo(
    () => (Array.isArray(data.missionStatus) ? data.missionStatus : []) as Array<Record<string, unknown>>,
    [data]
  );
  const criticalActions = useMemo(
    () => (Array.isArray(data.criticalActions) ? data.criticalActions : []) as MissionAction[],
    [data]
  );
  const sourceWarnings = useMemo(
    () => (Array.isArray(data.sourceWarnings) ? data.sourceWarnings : []) as SourceWarning[],
    [data]
  );

  const readiness = useMemo(() => {
    const healthy = missionStatus.filter((item) => String(item.state) === 'healthy').length;
    return `${healthy}/${missionStatus.length || 0}`;
  }, [missionStatus]);

  return (
    <WorkspaceShell
      title="Mission Control"
      subtitle="Unified SOC command surface with live threat posture, source warnings, lifecycle pivots, and readiness-driven next actions."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          SOC readiness {readiness}
        </span>
        <button
          className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200"
          onClick={() => onNavigate?.('settings')}
        >
          Open Control Plane
        </button>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {kpiTargets.map((item) => (
          <button
            key={item.key}
            className="rounded-[1.6rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onNavigate?.(item.target)}
          >
            <div className="text-xs uppercase tracking-[0.22em] text-slate-400">{item.label}</div>
            <div className="mt-3 text-3xl font-semibold text-white">{String(kpis[item.key] ?? 'N/A')}</div>
            <div className="mt-4 inline-flex items-center gap-2 text-xs uppercase tracking-[0.18em] text-cyan-200">
              Pivot
              <ExternalLink className="h-3 w-3" />
            </div>
          </button>
        ))}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_0.9fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Critical Actions</h3>
              <p className="mt-1 text-sm text-slate-400">Immediate pivots aligned to open alerts, cases, and source failures.</p>
            </div>
            <ShieldAlert className="h-5 w-5 text-rose-300" />
          </div>
          <div className="space-y-3">
            {criticalActions.length ? criticalActions.map((action) => (
              <button
                key={`${action.target}-${action.label}`}
                className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onNavigate?.(action.target)}
              >
                <div>
                  <div className="font-medium text-white">{action.label}</div>
                  <div className="mt-1 text-sm text-slate-400">{action.count} items need analyst attention.</div>
                </div>
                <div className="rounded-full border border-amber-400/20 bg-amber-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-amber-100">
                  {action.count}
                </div>
              </button>
            )) : (
              <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                No critical actions are currently queued.
              </div>
            )}
          </div>
        </section>

        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Mission Status</h3>
              <p className="mt-1 text-sm text-slate-400">Realtime view of ingestion, QA, compliance, and resilience.</p>
            </div>
            <Radar className="h-5 w-5 text-cyan-300" />
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            {missionStatus.map((item, index) => {
              const state = String(item.state || 'unknown');
              const tone =
                state === 'healthy'
                  ? 'border-emerald-400/20 bg-emerald-400/10 text-emerald-100'
                  : state === 'attention'
                    ? 'border-amber-400/20 bg-amber-400/10 text-amber-100'
                    : 'border-slate-500/20 bg-slate-500/10 text-slate-200';

              return (
                <div key={`${String(item.key)}-${index}`} className={`rounded-2xl border px-4 py-4 ${tone}`}>
                  <div className="text-xs uppercase tracking-[0.18em]">{String(item.key)}</div>
                  <div className="mt-2 text-sm font-medium">{state}</div>
                </div>
              );
            })}
          </div>
        </section>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.15fr_0.85fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Source Warnings</h3>
              <p className="mt-1 text-sm text-slate-400">Only real disconnected or stale integrations are shown here.</p>
            </div>
            <Wrench className="h-5 w-5 text-amber-300" />
          </div>
          <div className="space-y-3">
            {sourceWarnings.length ? sourceWarnings.map((warning) => (
              <button
                key={warning.id}
                className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: warning.name,
                    summary: 'Integration or log source needs remediation.',
                    detail: `${warning.vendor} • ${warning.status}`,
                    module: 'log-sources',
                    context: {
                      integration_id: warning.id,
                      name: warning.name,
                      vendor: warning.vendor,
                      status: warning.status,
                      updated_at: warning.updatedAt || ''
                    }
                  })
                }
              >
                <div>
                  <div className="font-medium text-white">{warning.name}</div>
                  <div className="mt-1 text-sm text-slate-400">{warning.vendor} · last update {warning.updatedAt ? new Date(warning.updatedAt).toLocaleString() : 'unknown'}</div>
                </div>
                <div className="rounded-full border border-rose-400/20 bg-rose-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-rose-100">
                  {warning.status}
                </div>
              </button>
            )) : (
              <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                No stale or disconnected sources reported by the backend.
              </div>
            )}
          </div>
        </section>

        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <CheckCircle2 className="h-5 w-5 text-emerald-300" />
              <h3 className="text-lg font-semibold text-white">Fast Paths</h3>
            </div>
            <div className="mt-4 grid gap-3">
              {[
                { label: 'Alert lifecycle board', target: 'alert-lifecycle' as ModuleId },
                { label: 'Investigation workspace', target: 'investigation-workspace' as ModuleId },
                { label: 'Wazuh endpoint visibility', target: 'wazuh-endpoint-visibility' as ModuleId },
                { label: 'Reports and evidence', target: 'reports' as ModuleId },
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() => onNavigate?.(item.target)}
                >
                  <span className="font-medium text-white">{item.label}</span>
                  <ExternalLink className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>

          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <Database className="h-5 w-5 text-cyan-300" />
              <h3 className="text-lg font-semibold text-white">Provenance</h3>
            </div>
            <div className="mt-4">
              <SourceProvenance sourceViews={payload?.sourceViews || []} warnings={payload?.warnings || []} />
            </div>
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
