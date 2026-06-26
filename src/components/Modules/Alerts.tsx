import { useEffect, useMemo, useState } from 'react';
import { Bell, Filter, Network, ShieldAlert } from 'lucide-react';
import { format } from 'date-fns';
import { api } from '../../services/api';
import type { CorrelatedAlert, Integration, SecurityAlert, ShellProps, ThreatEvent } from '../../types';

type AlertFilter = 'all' | 'syslog' | 'correlated' | 'critical';

function SeverityBadge({ severity }: { severity: SecurityAlert['severity'] | ThreatEvent['severity'] }) {
  const cls = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{severity}</span>;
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
          api.getAlerts(), api.getCorrelatedAlerts(), api.getThreatEvents(), api.getIntegrations()
        ]);
        setAlerts(alertData); setCorrelatedAlerts(correlatedData);
        setThreatEvents(threatData); setIntegrations(integrationData);
      } finally {
        if (!silent) setLoading(false);
      }
    };
    void fetchData();
    const interval = setInterval(() => void fetchData(true), 15000);
    return () => clearInterval(interval);
  }, []);

  const syslogEvents = useMemo(
    () => threatEvents.filter((e) => e.type.toLowerCase().includes('syslog') || e.source.toLowerCase().includes('sangfor')),
    [threatEvents]
  );
  const criticalAlerts = alerts.filter((a) => a.severity === 'critical');
  const criticalCorrelated = correlatedAlerts.filter((a) => a.severity === 'critical');
  const connectedSyslog = integrations.filter((i) => i.type === 'syslog' && i.status === 'connected');

  const eventRows = filter === 'syslog' ? syslogEvents : filter === 'critical' ? threatEvents.filter((e) => e.severity === 'critical') : threatEvents;
  const correlatedRows = filter === 'correlated' ? correlatedAlerts : filter === 'critical' ? criticalCorrelated : correlatedAlerts;

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Alerts & Event Stream</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Syslog ingestion, correlated detections, and escalation actions.</p>
        </div>
        <div className="flex items-center gap-3">
          <div className={`rounded-lg border border-soc-border bg-soc-surface px-3 py-1.5`}>
            <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Syslog</div>
            <div className="text-sm font-semibold text-soc-text">{connectedSyslog.length}</div>
          </div>
          <div className={`rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-1.5`}>
            <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-red/70">Critical</div>
            <div className="text-sm font-semibold text-soc-red">{criticalAlerts.length}</div>
          </div>
        </div>
      </div>

      {/* Filters */}
      <div className={`${card} flex items-center gap-3 p-3`}>
        <Filter className="h-4 w-4 shrink-0 text-soc-border-light" />
        <div className="flex flex-wrap gap-1.5">
          {[
            { id: 'all', label: `All (${alerts.length + threatEvents.length})` },
            { id: 'syslog', label: `Syslog (${syslogEvents.length})` },
            { id: 'correlated', label: `Correlated (${correlatedAlerts.length})` },
            { id: 'critical', label: `Critical (${criticalAlerts.length})` }
          ].map((item) => (
            <button
              key={item.id}
              className={`rounded px-2.5 py-1 text-xs font-semibold transition ${filter === item.id ? 'bg-soc-blue/15 text-soc-blue' : 'text-soc-text-dim hover:bg-soc-container-high hover:text-soc-text'}`}
              onClick={() => setFilter(item.id as AlertFilter)}
            >{item.label}</button>
          ))}
        </div>
      </div>

      {/* Event stream + correlated */}
      <div className="grid gap-4 xl:grid-cols-[1.1fr_0.9fr]">
        {/* Raw events */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Raw Event Stream</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Latest incoming security events</div>
            </div>
            <Network className="h-4 w-4 text-soc-blue" />
          </div>
          <div className="p-3">
            {loading ? (
              <div className="space-y-2">
                {[1, 2, 3].map((i) => <div key={i} className="h-20 animate-pulse rounded-lg border border-soc-border bg-soc-surface" />)}
              </div>
            ) : eventRows.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-6 text-sm text-soc-border-light">No events yet.</div>
            ) : (
              <div className="space-y-2">
                {eventRows.slice(0, 6).map((event) => (
                  <div key={event.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-2 min-w-0">
                        <span className={`h-2 w-2 shrink-0 rounded-full ${event.severity === 'critical' ? 'bg-soc-red' : event.severity === 'high' ? 'bg-soc-amber' : 'bg-soc-blue'}`} />
                        <span className="truncate text-sm font-medium text-soc-text">{event.type}</span>
                      </div>
                      <SeverityBadge severity={event.severity} />
                    </div>
                    <div className="mt-1.5 pl-4 text-xs text-soc-text-dim">{event.description}</div>
                    <div className="mt-1 pl-4 flex items-center justify-between">
                      <span className="text-[10px] text-soc-border-light">{event.source}</span>
                      <div className="flex gap-1">
                        <button
                          className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high"
                          onClick={() => onOpenDrawer?.({ kind: 'packet', title: event.type, summary: 'Raw event packet.', detail: event.description, module: 'forensics' })}
                        >Packet</button>
                        <button
                          className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high"
                          onClick={() => onNavigate?.('forensics')}
                        >Forensics</button>
                        <span className="font-soc-mono text-[10px] text-soc-border-light self-center ml-1">{format(event.timestamp, 'HH:mm:ss')}</span>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>

        {/* Correlated alerts */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Correlated Alerts</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Detection pipeline output</div>
            </div>
            <ShieldAlert className="h-4 w-4 text-soc-red" />
          </div>
          <div className="p-3">
            {loading ? (
              <div className="space-y-2">
                {[1, 2, 3].map((i) => <div key={i} className="h-20 animate-pulse rounded-lg border border-soc-border bg-soc-surface" />)}
              </div>
            ) : correlatedRows.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-6 text-sm text-soc-border-light">No correlated alerts yet.</div>
            ) : (
              <div className="space-y-2">
                {correlatedRows.slice(0, 6).map((alert) => (
                  <div key={alert.id} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                    <div className="flex items-center justify-between gap-2">
                      <span className="truncate text-sm font-medium text-soc-text">{alert.type}</span>
                      <SeverityBadge severity={alert.severity} />
                    </div>
                    <div className="mt-1.5 text-xs text-soc-text-dim">{alert.description}</div>
                    <div className="mt-1 flex items-center justify-between">
                      <span className="text-[10px] text-soc-border-light">Confidence {alert.confidence}%</span>
                      <div className="flex gap-1">
                        <button
                          className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high"
                          onClick={() => onOpenDrawer?.({ kind: 'packet', title: alert.type, summary: 'Correlated alert packet.', detail: alert.description, module: 'alerts' })}
                        >Packet</button>
                        <button
                          className="rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high"
                          onClick={() => onNavigate?.('reports')}
                        >Escalate</button>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Operational paths */}
      <div className={`${card} p-4`}>
        <div className="mb-3 flex items-center gap-2">
          <Bell className="h-4 w-4 text-soc-text-dim" />
          <div className="text-sm font-semibold text-soc-text">Operational Paths</div>
        </div>
        <div className="grid gap-2 md:grid-cols-2 xl:grid-cols-4">
          {[
            { label: 'Integrations', detail: 'Validate source health.', module: 'integrations' as const },
            { label: 'Forensics', detail: 'Inspect packet lineage.', module: 'forensics' as const },
            { label: 'Threat Intel', detail: 'Enrich indicators.', module: 'threat-intel' as const },
            { label: 'Dashboard', detail: 'Return to command view.', module: 'dashboard' as const }
          ].map((item) => (
            <button
              key={item.label}
              className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
              onClick={() => onNavigate?.(item.module)}
            >
              <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{item.label}</div>
              <div className="mt-1 text-sm text-soc-text">{item.detail}</div>
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
