import { useEffect, useMemo, useState } from 'react';
import { Database, Link2, Network, Shield, ShieldCheck, Waypoints, Workflow } from 'lucide-react';
import { api } from '../../../services/api';
import type { JsonObject, ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type IntegrationRow = Record<string, unknown>;
type RegisterRow = Record<string, unknown>;
type PlatformServiceRow = Record<string, unknown>;
type ProtocolCoverageRow = Record<string, unknown>;
type OemCapabilityRow = Record<string, unknown>;

function normalizeStatus(value: unknown) {
  const raw = String(value || '').toLowerCase();
  if (!raw) return 'not_configured';
  if (['connected', 'healthy', 'ok', 'live', 'fresh'].includes(raw)) return 'healthy';
  if (['configured', 'implemented', 'available'].includes(raw)) return 'configured';
  if (['error', 'failed'].includes(raw)) return 'error';
  if (['stale', 'degraded'].includes(raw)) return 'stale';
  if (['partial'].includes(raw)) return 'partial';
  if (['missing', 'not_configured'].includes(raw)) return 'not_configured';
  return raw;
}

function statusTone(status: string) {
  switch (status) {
    case 'healthy':
      return 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
    case 'configured':
      return 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200';
    case 'partial':
    case 'stale':
      return 'border-amber-400/20 bg-amber-400/10 text-amber-200';
    case 'error':
      return 'border-rose-400/20 bg-rose-400/10 text-rose-200';
    default:
      return 'border-white/10 bg-white/5 text-slate-300';
  }
}

function supportTone(mode: string) {
  switch (mode) {
    case 'native':
    case 'platform_integration':
      return 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
    case 'native_plus_generic':
      return 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200';
    case 'generic':
      return 'border-amber-400/20 bg-amber-400/10 text-amber-200';
    default:
      return 'border-white/10 bg-white/5 text-slate-300';
  }
}

function formatList(value: unknown) {
  return Array.isArray(value) ? value.map((item) => String(item)).join(', ') : String(value || 'Unavailable');
}

export default function IntegrationsHealth({ onOpenDrawer }: ShellProps) {
  const [integrationsPayload, setIntegrationsPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [settingsPayload, setSettingsPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [healthPayload, setHealthPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);

  useEffect(() => {
    void Promise.all([
      api.getSocIntegrations(),
      api.getSocSettings(),
      api.getSocSystemHealth(),
    ])
      .then(([integrationsResponse, settingsResponse, healthResponse]) => {
        setIntegrationsPayload(integrationsResponse as SocEnvelope<Record<string, unknown>>);
        setSettingsPayload(settingsResponse as SocEnvelope<Record<string, unknown>>);
        setHealthPayload(healthResponse as SocEnvelope<Record<string, unknown>>);
      })
      .catch(() => {
        setIntegrationsPayload(null);
        setSettingsPayload(null);
        setHealthPayload(null);
      });
  }, []);

  const integrationsData = useMemo(() => (integrationsPayload?.data || {}) as Record<string, unknown>, [integrationsPayload]);
  const settingsData = useMemo(() => (settingsPayload?.data || {}) as Record<string, unknown>, [settingsPayload]);
  const healthData = useMemo(() => (healthPayload?.data || {}) as Record<string, unknown>, [healthPayload]);
  const integrations = useMemo(
    () => (Array.isArray(integrationsData.integrations) ? integrationsData.integrations : []) as IntegrationRow[],
    [integrationsData]
  );
  const register = useMemo(
    () => (Array.isArray(integrationsData.register) ? integrationsData.register : []) as RegisterRow[],
    [integrationsData]
  );
  const platformServices = useMemo(
    () => (Array.isArray(integrationsData.platformServices) ? integrationsData.platformServices : []) as PlatformServiceRow[],
    [integrationsData]
  );
  const protocolCoverage = useMemo(
    () => (Array.isArray(integrationsData.protocolCoverage) ? integrationsData.protocolCoverage : []) as ProtocolCoverageRow[],
    [integrationsData]
  );
  const oemCatalog = useMemo(
    () => (Array.isArray(integrationsData.oemCatalog) ? integrationsData.oemCatalog : []) as OemCapabilityRow[],
    [integrationsData]
  );
  const services = useMemo(
    () => (healthData.services && typeof healthData.services === 'object' ? healthData.services : {}) as Record<string, unknown>,
    [healthData]
  );
  const grafanaUrl = String(settingsData.grafanaUrl || '/grafana');

  const lifecycleNodes = useMemo(() => {
    return [
      { label: 'Endpoint / Cloud', status: register.length ? 'healthy' : 'not_configured', detail: `${register.length} source rows in ingestion register` },
      { label: 'Wazuh Manager', status: normalizeStatus(platformServices.find((item) => String(item.label) === 'Wazuh Manager')?.status), detail: String(platformServices.find((item) => String(item.label) === 'Wazuh Manager')?.detail || 'No registered integration row') },
      { label: 'TheHive', status: normalizeStatus(platformServices.find((item) => String(item.label) === 'TheHive')?.status), detail: String(platformServices.find((item) => String(item.label) === 'TheHive')?.detail || 'No registered integration row') },
      { label: 'Cortex', status: normalizeStatus(platformServices.find((item) => String(item.label) === 'Cortex')?.status), detail: String(platformServices.find((item) => String(item.label) === 'Cortex')?.detail || 'No registered integration row') },
      { label: 'MISP', status: normalizeStatus(platformServices.find((item) => String(item.label) === 'MISP')?.status), detail: String(platformServices.find((item) => String(item.label) === 'MISP')?.detail || 'No registered integration row') },
      { label: 'Feedback Loop', status: integrations.length ? 'partial' : 'not_configured', detail: 'Feedback remains read-only until explicit response workflows are enabled.' },
    ];
  }, [integrations.length, platformServices, register.length]);

  const summaryCards = useMemo(() => {
    const healthyIntegrations = integrations.filter((item) => normalizeStatus(item.status) === 'healthy').length;
    const errorIntegrations = integrations.filter((item) => normalizeStatus(item.status) === 'error').length;
    const nativeProtocols = protocolCoverage.filter((item) => String(item.supportMode) === 'native').length;
    const configuredOems = oemCatalog.filter((item) => normalizeStatus(item.runtimeStatus) === 'healthy' || normalizeStatus(item.runtimeStatus) === 'partial').length;

    return [
      { label: 'Healthy Integrations', value: healthyIntegrations, icon: Link2 },
      { label: 'Source Register', value: register.length, icon: Database },
      { label: 'Protocol Paths', value: nativeProtocols, icon: Network },
      { label: 'OEMs In Use', value: configuredOems, icon: ShieldCheck },
      { label: 'Errors', value: errorIntegrations, icon: Workflow },
    ];
  }, [integrations, oemCatalog, protocolCoverage, register.length]);

  const openContext = (title: string, summary: string, detail: string, context: Record<string, unknown>) => {
    onOpenDrawer?.({
      kind: 'packet',
      title,
      summary,
      detail,
      module: 'integrations',
      context: context as JsonObject,
    });
  };

  return (
    <WorkspaceShell
      title="Integration Control Plane"
      subtitle="Actual configured health, actual source-ingestion truth, and an honest capability matrix for common protocols and OEM ecosystems."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={integrationsPayload?.generatedAt || new Date().toISOString()} freshnessMinutes={integrationsPayload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          Grafana: {grafanaUrl}
        </span>
        <span className="rounded-full border border-amber-400/20 bg-amber-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-amber-200">
          Runtime truth comes from integration rows and health endpoints only
        </span>
      </div>

      <div className="grid gap-4 md:grid-cols-3 xl:grid-cols-5">
        {summaryCards.map((item) => {
          const Icon = item.icon;
          return (
            <div key={item.label} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5">
              <div className="flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">{item.label}</div>
                <Icon className="h-4 w-4 text-cyan-300" />
              </div>
              <div className="mt-3 text-3xl font-semibold text-white">{item.value}</div>
            </div>
          );
        })}
      </div>

      <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
        <div className="mb-4 flex items-center gap-2">
          <Waypoints className="h-5 w-5 text-cyan-300" />
          <div>
            <h3 className="text-lg font-semibold text-white">SOC Integration Lifecycle</h3>
            <p className="mt-1 text-sm text-slate-400">This reflects what the platform is actually configured to use today, not an aspirational future state.</p>
          </div>
        </div>
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-6">
          {lifecycleNodes.map((node) => (
            <button
              key={node.label}
              className="rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => openContext(node.label, 'Integration lifecycle node.', `${node.status} • ${node.detail}`, node as Record<string, unknown>)}
            >
              <div className="flex items-center justify-between gap-3">
                <div className="text-sm font-medium text-white">{node.label}</div>
                <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${statusTone(normalizeStatus(node.status))}`}>
                  {normalizeStatus(node.status)}
                </span>
              </div>
              <div className="mt-3 text-sm text-slate-300">{node.detail}</div>
            </button>
          ))}
        </div>
      </section>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_0.9fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center gap-2">
            <Shield className="h-5 w-5 text-cyan-300" />
            <div>
              <h3 className="text-lg font-semibold text-white">Platform Service Status</h3>
              <p className="mt-1 text-sm text-slate-400">Configured state for Wazuh, TheHive, Cortex, MISP, Grafana, and core platform services.</p>
            </div>
          </div>
          <div className="space-y-3">
            {[
              ...platformServices,
              { label: 'Backend API', status: String(services.backend || 'unknown'), detail: 'From /api/soc/system-health', source: 'system-health' },
              { label: 'API Shim', status: String(services.apiShim || 'unknown'), detail: 'From /api/soc/system-health', source: 'system-health' },
              { label: 'PostgreSQL Runtime', status: String(services.postgres || 'unknown'), detail: 'From /api/soc/system-health', source: 'system-health' },
            ].map((service, index) => {
              const status = normalizeStatus(service.status);
              return (
                <button
                  key={`${String(service.label)}-${index}`}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() => openContext(String(service.label), 'Platform service status.', `${status} • ${String(service.detail || 'No detail')}`, service as Record<string, unknown>)}
                >
                  <div>
                    <div className="font-medium text-white">{String(service.label)}</div>
                    <div className="mt-1 text-sm text-slate-400">{String(service.detail || 'No detail available')}</div>
                  </div>
                  <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${statusTone(status)}`}>
                    {status}
                  </span>
                </button>
              );
            })}
          </div>
        </section>

        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center gap-2">
            <Database className="h-5 w-5 text-cyan-300" />
            <div>
              <h3 className="text-lg font-semibold text-white">Source Register</h3>
              <p className="mt-1 text-sm text-slate-400">Actual ingestion rows from `vw_log_source_ingestion_health`.</p>
            </div>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[760px]">
              <thead>
                <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                  <th className="px-3 py-3">Source</th>
                  <th className="px-3 py-3">Type</th>
                  <th className="px-3 py-3">Parser</th>
                  <th className="px-3 py-3">Health</th>
                </tr>
              </thead>
              <tbody>
                {register.length ? register.slice(0, 30).map((row, index) => (
                  <tr
                    key={`${String(row.source_name || row.name || 'source')}-${index}`}
                    className="cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5"
                    onClick={() => openContext(String(row.source_name || row.name || 'Log source'), 'Ingestion register detail.', `${String(row.health_status || row.status || 'unknown')} • ${String(row.source_type || row.type || 'unknown')}`, row)}
                  >
                    <td className="px-3 py-3">{String(row.source_name || row.name || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(row.source_type || row.type || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(row.parser_status || row.parser || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(row.health_status || row.status || 'Unknown')}</td>
                  </tr>
                )) : (
                  <tr>
                    <td colSpan={4} className="px-3 py-8 text-center text-sm text-slate-400">
                      No source-register rows are available.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>
      </div>

      <div className="grid gap-6 xl:grid-cols-[0.95fr_1.05fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center gap-2">
            <Network className="h-5 w-5 text-cyan-300" />
            <div>
              <h3 className="text-lg font-semibold text-white">Protocol Capability Matrix</h3>
              <p className="mt-1 text-sm text-slate-400">Native means implemented in backend. Generic means possible through existing collectors without a dedicated protocol handler. Planned means not implemented.</p>
            </div>
          </div>
          <div className="space-y-3">
            {protocolCoverage.map((protocol) => {
              const runtimeStatus = normalizeStatus(protocol.runtimeStatus);
              const supportMode = String(protocol.supportMode || 'unknown');
              return (
                <button
                  key={String(protocol.id)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() =>
                    openContext(
                      String(protocol.label),
                      'Protocol support detail.',
                      `${supportMode} • ${runtimeStatus}`,
                      protocol
                    )
                  }
                >
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div className="font-medium text-white">{String(protocol.label)}</div>
                    <div className="flex gap-2">
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${supportTone(supportMode)}`}>
                        {supportMode.replace(/_/g, ' ')}
                      </span>
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${statusTone(runtimeStatus)}`}>
                        {runtimeStatus}
                      </span>
                    </div>
                  </div>
                  <div className="mt-2 text-sm text-slate-300">{String(protocol.notes || 'No implementation note')}</div>
                  <div className="mt-3 text-xs uppercase tracking-[0.18em] text-slate-500">
                    Configured connectors: {String(protocol.configuredCount || 0)} • Healthy connectors: {String(protocol.healthyCount || 0)}
                  </div>
                </button>
              );
            })}
          </div>
        </section>

        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="mb-4 flex items-center gap-2">
            <ShieldCheck className="h-5 w-5 text-cyan-300" />
            <div>
              <h3 className="text-lg font-semibold text-white">OEM Coverage Matrix</h3>
              <p className="mt-1 text-sm text-slate-400">This shows what the platform can ingest natively or generically, and whether that OEM is actually configured right now.</p>
            </div>
          </div>
          <div className="space-y-3">
            {oemCatalog.map((vendor) => {
              const supportMode = String(vendor.supportMode || 'unknown');
              const runtimeStatus = normalizeStatus(vendor.runtimeStatus);
              return (
                <button
                  key={String(vendor.vendor)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() =>
                    openContext(
                      String(vendor.label || vendor.vendor || 'OEM'),
                      'OEM capability detail.',
                      `${supportMode} • ${runtimeStatus}`,
                      vendor
                    )
                  }
                >
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div>
                      <div className="font-medium text-white">{String(vendor.label || vendor.vendor || 'OEM')}</div>
                      <div className="mt-1 text-sm text-slate-400">{formatList(vendor.products)}</div>
                    </div>
                    <div className="flex gap-2">
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${supportTone(supportMode)}`}>
                        {supportMode.replace(/_/g, ' ')}
                      </span>
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${statusTone(runtimeStatus)}`}>
                        {runtimeStatus}
                      </span>
                    </div>
                  </div>
                  <div className="mt-3 text-xs uppercase tracking-[0.18em] text-slate-500">
                    Protocols: {formatList(vendor.protocols)}
                  </div>
                  <div className="mt-2 text-xs uppercase tracking-[0.18em] text-slate-500">
                    Configured rows: {String(vendor.configuredCount || 0)} • Healthy rows: {String(vendor.healthyCount || 0)}
                  </div>
                </button>
              );
            })}
          </div>
        </section>
      </div>

      <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
        <div className="mb-4">
          <h3 className="text-lg font-semibold text-white">Registered Connectors</h3>
          <p className="mt-1 text-sm text-slate-400">Actual rows in the `integrations` table. Status is taken from the integration registry, not from hardcoded UI copy.</p>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full min-w-[900px]">
            <thead>
              <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                <th className="px-3 py-3">Name</th>
                <th className="px-3 py-3">Vendor</th>
                <th className="px-3 py-3">Type</th>
                <th className="px-3 py-3">Status</th>
                <th className="px-3 py-3">Events</th>
                <th className="px-3 py-3">Last Sync</th>
              </tr>
            </thead>
            <tbody>
              {integrations.length ? integrations.slice(0, 40).map((integration) => {
                const status = normalizeStatus(integration.status);
                return (
                  <tr
                    key={String(integration.id)}
                    className="cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5"
                    onClick={() =>
                      openContext(
                        String(integration.name || 'Integration'),
                        'Registered connector detail.',
                        `${status} • ${String(integration.type || 'unknown type')} • ${String(integration.vendor || 'unknown vendor')}`,
                        integration
                      )
                    }
                  >
                    <td className="px-3 py-3">{String(integration.name || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(integration.vendor || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(integration.type || 'Unknown')}</td>
                    <td className="px-3 py-3">
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase tracking-[0.18em] ${statusTone(status)}`}>
                        {status}
                      </span>
                    </td>
                    <td className="px-3 py-3">{String(integration.events_received || integration.eventsReceived || 0)}</td>
                    <td className="px-3 py-3">{String(integration.last_sync || integration.lastSync || 'Unknown')}</td>
                  </tr>
                );
              }) : (
                <tr>
                  <td colSpan={6} className="px-3 py-8 text-center text-sm text-slate-400">
                    No registered integrations are present. The capability matrix above shows what can be onboarded without fabricating live configuration.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </WorkspaceShell>
  );
}
