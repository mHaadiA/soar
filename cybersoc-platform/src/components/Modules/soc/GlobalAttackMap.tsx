import { useEffect, useState } from 'react';
import { AlertTriangle, ShieldAlert, Target } from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type AttackRow = {
  id: string;
  timestamp: string | null;
  ip?: string | null;
  scope?: string | null;
  source_label: string | null;
  attack_type: string | null;
  severity: string | null;
  description: string | null;
  alert_id?: string | null;
};

export default function GlobalAttackMap({ onOpenDrawer }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);

  useEffect(() => {
    void api.getSocGlobalAttackMap()
      .then((response) => setPayload(response as SocEnvelope<Record<string, unknown>>))
      .catch(() => setPayload(null));
  }, []);

  const data = (payload?.data || {}) as Record<string, unknown>;
  const attacks = (Array.isArray(data.attacks) ? data.attacks : []) as AttackRow[];
  const publicEvents = (Array.isArray(data.public_ip_events) ? data.public_ip_events : []) as AttackRow[];
  const internalEvents = (Array.isArray(data.internal_events_sample) ? data.internal_events_sample : []) as AttackRow[];
  const displayedEvents = attacks.length ? attacks : publicEvents.length ? publicEvents : internalEvents;
  const geoip = (data.geoip || {}) as Record<string, unknown>;
  const sourceStatus = (data.event_source_status || {}) as Record<string, unknown>;
  const setupInstructions = (Array.isArray(data.setup_instructions) ? data.setup_instructions : []) as string[];
  const publicCount = Number(data.public_ip_event_count || publicEvents.length || 0);
  const internalCount = Number(data.internal_only_count || internalEvents.length || 0);
  const totalObserved = publicCount + internalCount;
  const mapReady = Boolean(geoip.configured) && attacks.length > 0;

  return (
    <WorkspaceShell
      title="Global Attack View"
      subtitle="Real threat-event telemetry only. Geolocation rendering stays disabled until a verified geo-enrichment source is configured."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.18em] ${mapReady ? 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200' : 'border-amber-400/20 bg-amber-400/10 text-amber-200'}`}>
          {mapReady ? 'GeoIP map enabled' : 'GeoIP map disabled until real enrichment is configured'}
        </span>
      </div>

      <div className="grid gap-4 md:grid-cols-3">
        {[
          { label: 'Observed IP Events', value: totalObserved, icon: ShieldAlert },
          { label: 'Public IP Events', value: publicCount, icon: AlertTriangle },
          { label: 'Internal IP Events', value: internalCount, icon: Target },
        ].map((item) => {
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
        <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
          <div>
            <div className="text-xs uppercase tracking-[0.2em] text-slate-500">GeoIP DB</div>
            <div className="mt-2 text-sm text-slate-200">{geoip.configured ? String(geoip.mmdb_path || 'configured') : 'Awaiting GeoLite2-City.mmdb'}</div>
          </div>
          <div>
            <div className="text-xs uppercase tracking-[0.2em] text-slate-500">Wazuh Indexer</div>
            <div className="mt-2 text-sm text-slate-200">{String(sourceStatus.wazuh_indexer || 'unknown')}</div>
          </div>
          <div>
            <div className="text-xs uppercase tracking-[0.2em] text-slate-500">Syslog</div>
            <div className="mt-2 text-sm text-slate-200">{String(sourceStatus.syslog_ingestion || 'unknown')}</div>
          </div>
          <div>
            <div className="text-xs uppercase tracking-[0.2em] text-slate-500">Last Event</div>
            <div className="mt-2 text-sm text-slate-200">{data.last_event_time ? new Date(String(data.last_event_time)).toLocaleString() : 'Awaiting live data'}</div>
          </div>
        </div>
      </section>

      <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
        <div className="mb-4">
          <h3 className="text-lg font-semibold text-white">Observed IP Threat Telemetry</h3>
          <p className="mt-1 text-sm text-slate-400">Rows are derived from real Wazuh/syslog/backend alert evidence. Country attribution stays off until GeoIP is actually configured.</p>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full min-w-[880px]">
            <thead>
              <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                <th className="px-3 py-3">Time</th>
                <th className="px-3 py-3">IP</th>
                <th className="px-3 py-3">Scope</th>
                <th className="px-3 py-3">Source</th>
                <th className="px-3 py-3">Attack Type</th>
                <th className="px-3 py-3">Severity</th>
                <th className="px-3 py-3">Description</th>
              </tr>
            </thead>
            <tbody>
              {displayedEvents.length ? displayedEvents.slice(0, 50).map((attack) => (
                <tr
                  key={attack.id}
                  className="cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5"
                  onClick={() =>
                    onOpenDrawer?.({
                      kind: 'packet',
                      title: String(attack.attack_type || 'Threat event'),
                      summary: String(attack.description || 'Recent threat-event telemetry.'),
                      detail: `${String(attack.severity || 'unknown')} • ${String(attack.source_label || 'unknown')}`,
                      module: 'global-attack-map',
                      context: {
                        event_id: attack.id,
                        timestamp: attack.timestamp || '',
                        source: attack.source_label || '',
                        attack_type: attack.attack_type || '',
                        severity: attack.severity || '',
                        description: attack.description || '',
                        ip: attack.ip || '',
                        scope: attack.scope || '',
                        alert_id: attack.alert_id || '',
                        geo_status: mapReady ? 'configured' : 'map_disabled'
                      }
                    })
                  }
                >
                  <td className="px-3 py-3">{attack.timestamp ? new Date(attack.timestamp).toLocaleString() : 'Unknown'}</td>
                  <td className="px-3 py-3">{attack.ip || 'Unknown'}</td>
                  <td className="px-3 py-3">{attack.scope || 'unknown'}</td>
                  <td className="px-3 py-3">{attack.source_label || 'Unknown'}</td>
                  <td className="px-3 py-3">{attack.attack_type || 'Unknown'}</td>
                  <td className="px-3 py-3">{attack.severity || 'Unknown'}</td>
                  <td className="px-3 py-3">{attack.description || 'No description available'}</td>
                </tr>
              )) : (
                <tr>
                  <td colSpan={7} className="px-3 py-8 text-center text-sm text-slate-400">
                    No public IP threat telemetry available. Configure GeoLite2-City.mmdb and forward firewall/WAF/VPN/syslog events to UDP/TCP 5514.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
        {!mapReady ? (
          <div className="mt-4 rounded-2xl border border-amber-400/20 bg-amber-400/10 p-4 text-sm text-amber-100">
            <div className="font-semibold">Map rendering is disabled truthfully.</div>
            <div className="mt-1 text-amber-100/80">
              {publicCount === 0 ? 'No public IP threat telemetry available. ' : ''}
              {setupInstructions.join(' ')}
            </div>
          </div>
        ) : null}
      </section>
    </WorkspaceShell>
  );
}
