import { useEffect, useMemo, useState } from 'react';
import { Bot, ClipboardList, Eye, ShieldCheck } from 'lucide-react';
import { api } from '../../../services/api';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

function summarizeFieldValue(value: unknown) {
  if (value == null || value === '') {
    return 'Unavailable';
  }

  if (Array.isArray(value)) {
    return value.length ? value.join(', ') : 'None';
  }

  if (typeof value === 'object') {
    const entries = Object.entries(value as Record<string, unknown>);
    return entries.length
      ? entries.slice(0, 8).map(([key, entryValue]) => `${key}: ${String(entryValue ?? 'Unavailable')}`).join(' | ')
      : 'No structured values';
  }

  return String(value);
}

export default function InvestigationWorkspace({ onNavigate, onOpenDrawer }: ShellProps) {
  const [alertId, setAlertId] = useState('');
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);

  useEffect(() => {
    const stored = window.localStorage.getItem('cybersoc-investigation-alert-id') || '';
    setAlertId(stored);
  }, []);

  useEffect(() => {
    if (!alertId) {
      setPayload(null);
      return;
    }

    void api.getSocAlertDetail(alertId)
      .then((response) => setPayload(response as SocEnvelope<Record<string, unknown>>))
      .catch(() => setPayload(null));
  }, [alertId]);

  const data = (payload?.data || {}) as Record<string, unknown>;
  const alert = (data.alert && typeof data.alert === 'object' ? data.alert : {}) as Record<string, unknown>;
  const related = (data.related && typeof data.related === 'object' ? data.related : {}) as Record<string, unknown>;
  const timeline = (Array.isArray(data.timeline) ? data.timeline : []) as Array<Record<string, unknown>>;
  const parsedFields = (alert.parsedFields && typeof alert.parsedFields === 'object' ? alert.parsedFields : {}) as Record<string, unknown>;

  const nextActions = useMemo(() => {
    return [
      { label: 'Manual branch', detail: 'Review log fields, source telemetry, and timeline evidence before any response action.' },
      { label: 'Automated branch', detail: 'SOAR execution stays approval-gated until a backend response workflow is explicitly enabled.' },
      { label: 'Case handling', detail: related.incident ? 'Incident already linked. Continue in Incidents.' : 'Create or link an incident if escalation is required.' },
    ];
  }, [related.incident]);

  if (!alertId) {
    return (
      <WorkspaceShell
        title="Investigation Workspace"
        subtitle="Open an alert from Alerts or Alert Lifecycle to load timeline, raw evidence, related context, and next actions."
      >
        <div className="rounded-[1.75rem] border border-dashed border-white/10 bg-white/[0.04] p-6 text-sm text-slate-400">
          No alert has been selected for investigation yet. Start from Alerts or Alert Lifecycle.
        </div>
      </WorkspaceShell>
    );
  }

  return (
    <WorkspaceShell
      title="Investigation Workspace"
      subtitle="Timeline, parsed fields, raw evidence, asset context, incident linkage, and safe next-step guidance."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={payload?.dataFreshness?.eventFreshnessMinutes ?? null} />
        <button
          className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300"
          onClick={() => onNavigate?.('alert-lifecycle')}
        >
          Return To Lifecycle
        </button>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.15fr_0.85fr]">
        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <Eye className="h-5 w-5 text-cyan-300" />
              <div>
                <h3 className="text-lg font-semibold text-white">{String(alert.title || alert.id || alertId)}</h3>
                <p className="mt-1 text-sm text-slate-400">{String(alert.description || 'No description available.')}</p>
              </div>
            </div>
            <div className="mt-4 grid gap-3 md:grid-cols-2">
              {[
                ['Severity', alert.severity],
                ['Status', alert.status],
                ['Source', alert.source],
                ['MITRE', `${String(alert.mitreTactic || 'Unavailable')} / ${String(alert.mitreTechnique || 'Unavailable')}`],
                ['Asset', (related.asset as Record<string, unknown> | undefined)?.name || 'No linked asset'],
                ['Case', (related.incident as Record<string, unknown> | undefined)?.incidentNumber || 'No linked case'],
              ].map(([label, value]) => (
                <div key={String(label)} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-xs uppercase tracking-[0.18em] text-slate-500">{String(label)}</div>
                  <div className="mt-2 text-sm text-white">{String(value || 'Unavailable')}</div>
                </div>
              ))}
            </div>
          </div>

          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <ClipboardList className="h-5 w-5 text-emerald-300" />
              <h3 className="text-lg font-semibold text-white">Timeline</h3>
            </div>
            <div className="mt-4 space-y-3">
              {timeline.length ? timeline.map((item, index) => (
                <div key={`${String(item.stage)}-${index}`} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-sm font-medium text-white">{String(item.stage || item.label || 'Stage')}</div>
                  <div className="mt-1 text-xs uppercase tracking-[0.18em] text-slate-500">{String(item.timestamp || 'Untracked')}</div>
                  {item.note ? <div className="mt-2 text-sm text-slate-300">{String(item.note)}</div> : null}
                </div>
              )) : (
                <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                  No investigation timeline has been derived yet.
                </div>
              )}
            </div>
          </div>
        </section>

        <section className="space-y-4">
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <ShieldCheck className="h-5 w-5 text-cyan-300" />
              <h3 className="text-lg font-semibold text-white">Parsed Fields</h3>
            </div>
            <div className="mt-4 space-y-3">
              {Object.keys(parsedFields).length ? Object.entries(parsedFields).map(([key, value]) => (
                <div key={key} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-xs uppercase tracking-[0.18em] text-slate-500">{key.replace(/_/g, ' ')}</div>
                  <div className="mt-2 text-sm text-white">{summarizeFieldValue(value)}</div>
                </div>
              )) : (
                <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                  Parsed field output is unavailable for this alert.
                </div>
              )}
            </div>
          </div>

          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="flex items-center gap-3">
              <Bot className="h-5 w-5 text-amber-300" />
              <h3 className="text-lg font-semibold text-white">Next Action Panel</h3>
            </div>
            <div className="mt-4 space-y-3">
              {nextActions.map((item) => (
                <div key={item.label} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-sm font-medium text-white">{item.label}</div>
                  <div className="mt-2 text-sm text-slate-300">{item.detail}</div>
                </div>
              ))}
            </div>
            <div className="mt-4 grid gap-3">
              <button
                className="rounded-2xl bg-cyan-400 px-4 py-3 text-sm font-medium text-slate-950 transition hover:bg-cyan-300"
                onClick={() =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(alert.title || alert.id || alertId),
                    summary: 'Investigation detail opened from the workspace.',
                    detail: String(alert.description || 'No description available.'),
                    module: 'alerts',
                    context: {
                      alert_id: String(alert.id || alertId),
                      severity: String(alert.severity || ''),
                      status: String(alert.status || '')
                    }
                  })
                }
              >
                Open Context Pane
              </button>
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-slate-400"
                disabled
              >
                SOAR execution blocked: backend workflow not enabled
              </button>
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10"
                onClick={() => onNavigate?.('incidents')}
              >
                Open Incident Workspace
              </button>
            </div>
          </div>
        </section>
      </div>
    </WorkspaceShell>
  );
}
