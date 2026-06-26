import { useEffect, useMemo, useState } from 'react';
import { Bell, Filter, Network, ShieldAlert } from 'lucide-react';
import { format } from 'date-fns';
import { api } from '../../services/api';
import type { CorrelatedAlert, Integration, SecurityAlert, ShellProps, ThreatEvent } from '../../types';

type AlertFilter = 'all' | 'syslog' | 'correlated' | 'critical';

function SeverityBadge({ severity }: { severity: SecurityAlert['severity'] | ThreatEvent['severity'] }) {
  const tone =
    severity === 'critical'
      ? 'border-rose-400/20 bg-rose-400/10 text-rose-200'
      : severity === 'high'
        ? 'border-amber-400/20 bg-amber-400/10 text-amber-200'
        : severity === 'medium'
          ? 'border-cyan-400/20 bg-cyan-400/10 text-cyan-200'
          : 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200';
  return <span className={`rounded-full border px-3 py-1 text-[11px] uppercase tracking-[0.2em] ${tone}`}>{severity}</span>;
}

function RelativeTime({ value }: { value: Date }) {
  const deltaMinutes = Math.floor((Date.now() - value.getTime()) / 60000);
  if (deltaMinutes < 1) return <span>just now</span>;
  if (deltaMinutes < 60) return <span>{deltaMinutes}m ago</span>;
  const hours = Math.floor(deltaMinutes / 60);
  if (hours < 24) return <span>{hours}h ago</span>;
  return <span>{Math.floor(hours / 24)}d ago</span>;
}

export default function Alerts({ onNavigate, onOpenDrawer }: ShellProps) {
  const [alerts, setAlerts] = useState<SecurityAlert[]>([]);
  const [correlatedAlerts, setCorrelatedAlerts] = useState<CorrelatedAlert[]>([]);
  const [threatEvents, setThreatEvents] = useState<ThreatEvent[]>([]);
  const [integrations, setIntegrations] = useState<Integration[]>([]);
  const [filter, setFilter] = useState<AlertFilter>('all');
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async (silent = false) => {
      if (!silent) setLoading(true);
      try {
        const [alertData, correlatedData, threatData, integrationData] = await Promise.all([
          api.getAlerts(),
          api.getCorrelatedAlerts(),
          api.getThreatEvents(),
          api.getIntegrations()
        ]);
        setAlerts(alertData);
        setCorrelatedAlerts(correlatedData);
        setThreatEvents(threatData);
        setIntegrations(integrationData);
      } finally {
        if (!silent) setLoading(false);
      }
    };

    void fetchData();
    const interval = setInterval(() => void fetchData(true), 15000);
    return () => clearInterval(interval);
  }, []);

  const syslogEvents = useMemo(
    () => threatEvents.filter((event) => {
      const t = event.type.toLowerCase();
      const s = event.source.toLowerCase();
      return t.includes('syslog') || t.includes('sangfor') || t.includes('fortinet') || t.includes('fortianalyzer') || s.includes('sangfor') || s.includes('fortinet');
    }),
    [threatEvents]
  );
  const criticalAlerts = alerts.filter((alert) => alert.severity === 'critical');
  const criticalCorrelated = correlatedAlerts.filter((alert) => alert.severity === 'critical');
  const connectedSyslog = integrations.filter((integration) => integration.type === 'syslog' && integration.status === 'connected');

  const eventRows =
    filter === 'syslog'
      ? syslogEvents
      : filter === 'critical'
        ? threatEvents.filter((event) => event.severity === 'critical')
        : threatEvents;

  const correlatedRows =
    filter === 'correlated'
      ? correlatedAlerts
      : filter === 'critical'
        ? criticalCorrelated
        : correlatedAlerts;

  return (
    <div className="space-y-6">
      <section className="overflow-hidden rounded-[2rem] border border-white/10 bg-gradient-to-br from-slate-950/95 via-slate-950/80 to-cyan-950/40 p-6 shadow-[0_24px_90px_rgba(0,0,0,0.28)] backdrop-blur-xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="flex items-center gap-2 text-xs uppercase tracking-[0.28em] text-cyan-200/80">
              <Bell className="h-4 w-4" />
              Alert operations
            </div>
            <h2 className="mt-3 text-3xl font-semibold text-white">Alerts & Event Stream</h2>
            <p className="mt-3 max-w-3xl text-sm leading-6 text-slate-300">
              Focused operator view for real syslog ingestion, correlated detections, and escalation actions.
            </p>
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="rounded-2xl border border-white/10 bg-white/5 p-4">
              <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Syslog integrations</div>
              <div className="mt-2 text-2xl font-semibold text-white">{connectedSyslog.length}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 p-4">
              <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Critical alerts</div>
              <div className="mt-2 text-2xl font-semibold text-white">{criticalAlerts.length}</div>
            </div>
          </div>
        </div>
      </section>

      <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
        <div className="mb-4 flex items-center justify-between">
          <div>
            <h3 className="text-lg font-semibold text-white">Filters</h3>
            <p className="mt-1 text-sm text-slate-400">Switch between raw and correlated views.</p>
          </div>
          <Filter className="h-5 w-5 text-slate-400" />
        </div>
        <div className="flex flex-wrap gap-2">
          {[
            { id: 'all', label: `All (${alerts.length + threatEvents.length})` },
            { id: 'syslog', label: `Syslog (${syslogEvents.length})` },
            { id: 'correlated', label: `Correlated (${correlatedAlerts.length})` },
            { id: 'critical', label: `Critical (${criticalAlerts.length})` }
          ].map((item) => (
            <button
              key={item.id}
              className={`rounded-full border px-3 py-1.5 text-xs uppercase tracking-[0.18em] transition ${
                filter === item.id ? 'border-cyan-400/30 bg-cyan-400/10 text-cyan-200' : 'border-white/10 bg-white/5 text-slate-300 hover:bg-white/10'
              }`}
              onClick={() => setFilter(item.id as AlertFilter)}
            >
              {item.label}
            </button>
          ))}
        </div>
      </section>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_0.9fr]">
        <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Raw Event Stream</h3>
              <p className="mt-1 text-sm text-slate-400">Latest incoming security events.</p>
            </div>
            <Network className="h-5 w-5 text-cyan-300" />
          </div>
          {loading ? (
            <div className="space-y-3">
              {Array.from({ length: 3 }).map((_, index) => <div key={index} className="h-24 animate-pulse rounded-2xl border border-white/10 bg-white/5" />)}
            </div>
          ) : eventRows.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-white/10 bg-white/5 p-6 text-sm text-slate-400">No events yet.</div>
          ) : (
            <div className="space-y-3">
              {eventRows.slice(0, 6).map((event) => (
                <div key={event.id} className="rounded-2xl border border-white/10 bg-slate-950/50 p-4">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div className="text-xs uppercase tracking-[0.2em] text-slate-500">{format(event.timestamp, 'MMM d, HH:mm:ss')} • <RelativeTime value={event.timestamp} /></div>
                    <SeverityBadge severity={event.severity} />
                  </div>
                  <div className="mt-2 font-medium text-white">{event.type}</div>
                  <div className="mt-1 text-sm text-slate-300">{event.description}</div>
                  <div className="mt-2 text-xs text-slate-500">{event.source} → {event.destination}</div>
                  <div className="mt-3 flex gap-2">
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: event.type, summary: 'Raw event packet detail.', detail: event.description, module: 'forensics' })}>
                      Packet
                    </button>
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onNavigate?.('forensics')}>
                      Forensics
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-lg font-semibold text-white">Correlated Alerts</h3>
              <p className="mt-1 text-sm text-slate-400">Detection pipeline output.</p>
            </div>
            <ShieldAlert className="h-5 w-5 text-rose-300" />
          </div>
          {loading ? (
            <div className="space-y-3">
              {Array.from({ length: 3 }).map((_, index) => <div key={index} className="h-24 animate-pulse rounded-2xl border border-white/10 bg-white/5" />)}
            </div>
          ) : correlatedRows.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-white/10 bg-white/5 p-6 text-sm text-slate-400">No correlated alerts yet.</div>
          ) : (
            <div className="space-y-3">
              {correlatedRows.slice(0, 6).map((alert) => (
                <div key={alert.id} className="rounded-2xl border border-white/10 bg-slate-950/50 p-4">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <div className="text-xs uppercase tracking-[0.2em] text-slate-500">{format(alert.createdAt, 'MMM d, HH:mm:ss')}</div>
                    <SeverityBadge severity={alert.severity} />
                  </div>
                  <div className="mt-2 font-medium text-white">{alert.type}</div>
                  <div className="mt-1 text-sm text-slate-300">{alert.description}</div>
                  <div className="mt-2 text-xs text-slate-500">Source {alert.source} • Confidence {alert.confidence}%</div>
                  <div className="mt-3 flex gap-2">
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: alert.type, summary: 'Correlated alert packet.', detail: alert.description, module: 'alerts' })}>
                      Packet
                    </button>
                    <button className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-200 transition hover:bg-white/10" onClick={() => onNavigate?.('reports')}>
                      Escalate
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </section>
      </div>

      <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.24)] backdrop-blur-xl">
        <div className="mb-4 flex items-center justify-between">
          <div>
            <h3 className="text-lg font-semibold text-white">Operational Paths</h3>
            <p className="mt-1 text-sm text-slate-400">Move directly to the next response module.</p>
          </div>
        </div>
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
          {[
            { label: 'Integrations', detail: 'Validate source health.', module: 'integrations' as const },
            { label: 'Forensics', detail: 'Inspect packet lineage.', module: 'forensics' as const },
            { label: 'Threat Intel', detail: 'Enrich indicators.', module: 'threat-intel' as const },
            { label: 'Dashboard', detail: 'Return to command view.', module: 'dashboard' as const }
          ].map((item) => (
            <button key={item.label} className="rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.(item.module)}>
              <div className="text-sm uppercase tracking-[0.22em] text-slate-500">{item.label}</div>
              <div className="mt-2 font-medium text-white">{item.detail}</div>
            </button>
          ))}
        </div>
      </section>
    </div>
  );
}
