import { useEffect, useState } from 'react';
import { Activity, Shield, Users } from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

export default function WazuhWorkspace({ onOpenDrawer }: ShellProps) {
  const [statusPayload, setStatusPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [agentsPayload, setAgentsPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);

  useEffect(() => {
    void Promise.all([api.getSocWazuhStatus(), api.getSocWazuhAgents()])
      .then(([status, agents]) => {
        setStatusPayload(status as SocEnvelope<Record<string, unknown>>);
        setAgentsPayload(agents as SocEnvelope<Record<string, unknown>>);
      })
      .catch(() => {
        setStatusPayload(null);
        setAgentsPayload(null);
      });
  }, []);

  const status = (statusPayload?.data || {}) as Record<string, unknown>;
  const manager = (status.manager && typeof status.manager === 'object' ? status.manager : {}) as Record<string, unknown>;
  const agentsSummary = (status.agents && typeof status.agents === 'object' ? status.agents : {}) as Record<string, unknown>;
  const latestAlerts = (Array.isArray(status.latestAlerts) ? status.latestAlerts : []) as Array<Record<string, unknown>>;
  const agents = ((agentsPayload?.data || {}) as Record<string, unknown>).agents as Array<Record<string, unknown>> | undefined;

  return (
    <WorkspaceShell
      title="Wazuh Workspace"
      subtitle="Manager and API configuration state, agent visibility, endpoint telemetry, latest Wazuh alerts, and onboarding commands."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={statusPayload?.generatedAt || new Date().toISOString()} freshnessMinutes={null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          {statusPayload?.freshness.status || 'empty'}
        </span>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Manager', value: String(manager.status || 'not_configured'), icon: Shield },
          { label: 'Agents', value: String(agentsSummary.total ?? 'unavailable'), icon: Users },
          { label: 'Active', value: String(agentsSummary.active ?? 'unavailable'), icon: Activity },
          { label: 'Disconnected', value: String(agentsSummary.disconnected ?? 'unavailable'), icon: Activity }
        ].map((item) => {
          const Icon = item.icon;
          return (
            <div key={item.label} className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5">
              <div className="flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">{item.label}</div>
                <Icon className="h-4 w-4 text-cyan-300" />
              </div>
              <div className="mt-3 text-2xl font-semibold text-white">{item.value}</div>
            </div>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1fr_1fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <h3 className="text-lg font-semibold text-white">Agent Inventory</h3>
          <div className="mt-4 overflow-x-auto">
            <table className="w-full min-w-[680px]">
              <thead>
                <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                  <th className="px-3 py-3">Hostname</th>
                  <th className="px-3 py-3">Source IP</th>
                  <th className="px-3 py-3">Status</th>
                  <th className="px-3 py-3">Onboarding</th>
                  <th className="px-3 py-3">Last Seen</th>
                </tr>
              </thead>
              <tbody>
                {(agents || []).map((agent) => (
                  <tr
                    key={String(agent.assetId || agent.hostname || agent.sourceIp)}
                    className="cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5"
                    onClick={() =>
                      onOpenDrawer?.({
                        kind: 'packet',
                        title: String(agent.hostname || agent.assetId || 'Wazuh agent'),
                        summary: 'Wazuh agent detail and endpoint linkage.',
                        detail: `${String(agent.status || 'unknown')} • ${String(agent.sourceIp || 'unknown')}`,
                        module: 'wazuh-endpoint-visibility',
                        context: {
                          agent_id: String(agent.assetId || agent.hostname || agent.sourceIp || ''),
                          assetId: String(agent.assetId || ''),
                          hostname: String(agent.hostname || ''),
                          sourceIp: String(agent.sourceIp || ''),
                          status: String(agent.status || ''),
                          lastSeen: String(agent.lastSeen || '')
                        }
                      })
                    }
                  >
                    <td className="px-3 py-3">{String(agent.hostname || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(agent.sourceIp || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(agent.status || 'Unknown')}</td>
                    <td className="px-3 py-3">{String(agent.onboardingStatus || 'Unknown')}</td>
                    <td className="px-3 py-3">{agent.lastSeen ? new Date(String(agent.lastSeen)).toLocaleString() : 'Unknown'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <h3 className="text-lg font-semibold text-white">Latest Wazuh Alerts</h3>
            <div className="mt-4 space-y-3">
              {latestAlerts.length ? latestAlerts.slice(0, 6).map((alert) => (
                <button
                  key={String(alert.id)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() =>
                    onOpenDrawer?.({
                      kind: 'packet',
                      title: String(alert.type || alert.id),
                      summary: String(alert.description || 'Wazuh event'),
                      detail: `${String(alert.severity || 'unknown')} • ${String(alert.source || 'unknown')}`,
                      module: 'wazuh-endpoint-visibility'
                    })
                  }
                >
                  <div className="text-sm font-medium text-white">{String(alert.type || alert.id)}</div>
                  <div className="mt-1 text-sm text-slate-400">{String(alert.description || '')}</div>
                </button>
              )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No Wazuh alerts returned.</div>}
            </div>
          </div>

          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <h3 className="text-lg font-semibold text-white">Onboarding Commands</h3>
            <div className="mt-4 space-y-3">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.2em] text-slate-500">Linux</div>
                <div className="mt-2 break-all font-mono text-sm text-slate-200">{String(((status.onboardingCommands as Record<string, unknown>) || {}).linux || 'Unavailable')}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.2em] text-slate-500">Windows</div>
                <div className="mt-2 break-all font-mono text-sm text-slate-200">{String(((status.onboardingCommands as Record<string, unknown>) || {}).windows || 'Unavailable')}</div>
              </div>
            </div>
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
