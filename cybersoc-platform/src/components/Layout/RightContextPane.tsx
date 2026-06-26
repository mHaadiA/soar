import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { ExternalLink, PlayCircle, Shield, X } from 'lucide-react';
import { api } from '../../services/api';
import type { AuthUser, ModuleId, ShellAction } from '../../types';

interface RightContextPaneProps {
  isOpen: boolean;
  onClose: () => void;
  onNavigate?: (module: ModuleId) => void;
  selection: ShellAction | null;
  currentUser?: AuthUser | null;
}

type DetailPayload = Record<string, unknown> | null;

function readContextValue(selection: ShellAction | null, ...keys: string[]) {
  if (!selection?.context) {
    return '';
  }

  for (const key of keys) {
    const value = selection.context[key];
    if (value != null && value !== '') {
      return String(value);
    }
  }

  return '';
}

function formatValue(value: unknown) {
  if (value == null || value === '') {
    return 'Unavailable';
  }

  if (Array.isArray(value)) {
    return value.length ? value.join(', ') : 'None';
  }

  if (typeof value === 'object') {
    const entries = Object.entries(value as Record<string, unknown>);
    if (!entries.length) {
      return 'No structured values';
    }

    return entries
      .slice(0, 8)
      .map(([key, entryValue]) => `${key}: ${Array.isArray(entryValue) ? entryValue.join(', ') : String(entryValue ?? 'Unavailable')}`)
      .join('\n');
  }

  return String(value);
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="space-y-3">
      <h4 className="text-[10px] font-black uppercase tracking-[0.28em] text-slate-500">{title}</h4>
      {children}
    </section>
  );
}

function KeyValueGrid({ rows }: { rows: Array<{ label: string; value: unknown }> }) {
  return (
    <div className="grid gap-3">
      {rows.map((row) => (
        <div key={row.label} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
          <div className="text-[10px] font-black uppercase tracking-[0.2em] text-slate-500">{row.label}</div>
          <div className="mt-2 whitespace-pre-wrap break-words text-sm text-slate-200">{formatValue(row.value)}</div>
        </div>
      ))}
    </div>
  );
}

function RawEvidence({ value }: { value: unknown }) {
  return (
    <Section title="Raw Evidence">
      <pre className="max-h-72 overflow-auto rounded-2xl border border-white/10 bg-slate-950/60 p-4 text-xs text-slate-300">
        {JSON.stringify(value ?? {}, null, 2)}
      </pre>
    </Section>
  );
}

export default function RightContextPane({ isOpen, onClose, onNavigate, selection, currentUser }: RightContextPaneProps) {
  const [detailPayload, setDetailPayload] = useState<DetailPayload>(null);
  const [loading, setLoading] = useState(false);
  const [mutationMessage, setMutationMessage] = useState('');

  useEffect(() => {
    if (!isOpen || !selection) {
      setDetailPayload(null);
      setMutationMessage('');
      return;
    }

    const alertId = readContextValue(selection, 'alert_id', 'id');
    const assetId = readContextValue(selection, 'asset_id', 'id');
    const incidentId = readContextValue(selection, 'incident_id', 'id');
    const iocId = readContextValue(selection, 'ioc_id', 'id');
    const agentId = readContextValue(selection, 'agent_id', 'assetId');

    const detailLoader = async () => {
      setLoading(true);
      setMutationMessage('');

      try {
        if (selection.module === 'alerts' || selection.module === 'alert-lifecycle') {
          if (alertId) {
            const payload = await api.getSocAlertDetail(alertId);
            setDetailPayload((payload.data || {}) as DetailPayload);
            return;
          }
        }

        if (selection.module === 'assets' || selection.module === 'asset-management') {
          if (assetId) {
            const payload = await api.getSocAssetDetail(assetId);
            setDetailPayload((payload.data || {}) as DetailPayload);
            return;
          }
        }

        if (selection.module === 'incidents') {
          if (incidentId) {
            const payload = await api.getSocIncidentDetail(incidentId);
            setDetailPayload((payload.data || {}) as DetailPayload);
            return;
          }
        }

        if (selection.module === 'threat-intel' || selection.module === 'threat-intelligence') {
          if (iocId) {
            const payload = await api.getSocIocDetail(iocId);
            setDetailPayload((payload.data || {}) as DetailPayload);
            return;
          }
        }

        if (selection.module === 'wazuh-endpoint-visibility' && agentId) {
          const payload = await api.getSocWazuhAgentDetail(agentId);
          setDetailPayload((payload.data || {}) as DetailPayload);
          return;
        }

        setDetailPayload(selection.context ? { context: selection.context } : null);
      } catch {
        setDetailPayload(selection.context ? { context: selection.context } : null);
      } finally {
        setLoading(false);
      }
    };

    void detailLoader();
  }, [isOpen, selection]);

  const alertDetail = useMemo(() => {
    if (!detailPayload || !('alert' in detailPayload)) {
      return null;
    }

    return detailPayload.alert as Record<string, unknown>;
  }, [detailPayload]);

  const assetDetail = useMemo(() => {
    if (!detailPayload || !('asset' in detailPayload)) {
      return null;
    }

    return detailPayload.asset as Record<string, unknown>;
  }, [detailPayload]);

  const incidentDetail = useMemo(() => {
    if (!detailPayload || !('incident' in detailPayload)) {
      return null;
    }

    return detailPayload.incident as Record<string, unknown>;
  }, [detailPayload]);

  const iocDetail = useMemo(() => {
    if (!detailPayload || !('ioc' in detailPayload)) {
      return null;
    }

    return detailPayload.ioc as Record<string, unknown>;
  }, [detailPayload]);

  const handleStartInvestigation = () => {
    const alertId = readContextValue(selection, 'alert_id', 'id');
    if (alertId) {
      window.localStorage.setItem('cybersoc-investigation-alert-id', alertId);
    }
    onNavigate?.('investigation-workspace');
    onClose();
  };

  const handleCreateIncident = async () => {
    const alertId = readContextValue(selection, 'alert_id', 'id');
    if (!alertId) {
      return;
    }

    try {
      setMutationMessage('Creating incident...');
      const result = await api.createSocIncidentFromAlert(alertId);
      setMutationMessage(`Incident ${result.incidentNumber} created.`);
      onNavigate?.('incidents');
    } catch (error) {
      setMutationMessage(error instanceof Error ? error.message : 'Incident creation failed');
    }
  };

  if (!isOpen || !selection) return null;

  const safeActions = (alertDetail?.safeActions as Record<string, { enabled?: boolean; reason?: string }> | undefined) || {};
  const related = (detailPayload?.related && typeof detailPayload.related === 'object' ? detailPayload.related : {}) as Record<string, unknown>;
  const timeline = Array.isArray(detailPayload?.timeline) ? (detailPayload?.timeline as Array<Record<string, unknown>>) : [];
  const rawEvidence = detailPayload?.rawEvent ?? detailPayload?.context ?? selection.context;

  return (
    <aside
      className="w-[28rem] max-w-full border-l backdrop-blur-xl flex flex-col h-full animate-in slide-in-from-right duration-300"
      style={{
        backgroundColor: 'var(--theme-surface)',
        borderColor: 'var(--theme-border)'
      }}
    >
      <div className="p-6 border-b flex items-center justify-between" style={{ borderColor: 'var(--theme-border)' }}>
        <div className="flex items-center gap-3">
          <div
            className="p-2 rounded-lg"
            style={{
              backgroundColor: 'rgba(var(--theme-primary), 0.1)',
              color: 'var(--theme-primary)'
            }}
          >
            <Shield className="h-5 w-5" />
          </div>
          <div>
            <h2 className="text-xs font-black text-white uppercase tracking-widest">{selection.kind} Workspace</h2>
            <p className="text-[10px] font-bold uppercase tracking-[0.2em]" style={{ color: 'var(--theme-muted)' }}>
              {selection.module || 'context-pane'}
            </p>
          </div>
        </div>
        <button onClick={onClose} className="p-2 hover:bg-white/5 rounded-lg transition-colors">
          <X className="h-4 w-4 text-slate-400" />
        </button>
      </div>

      <div className="flex-1 overflow-y-auto p-6 space-y-8 custom-scrollbar">
        <div>
          <h3 className="text-xl font-black text-white leading-tight tracking-tighter">{selection.title}</h3>
          <p className="mt-3 text-sm leading-6 text-slate-300">{selection.summary}</p>
          {selection.detail ? <p className="mt-2 text-xs uppercase tracking-[0.18em] text-slate-500">{selection.detail}</p> : null}
          {mutationMessage ? <div className="mt-3 rounded-xl border border-cyan-400/20 bg-cyan-400/10 px-3 py-2 text-xs text-cyan-100">{mutationMessage}</div> : null}
        </div>

        {loading ? (
          <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-sm text-slate-400">Loading context...</div>
        ) : null}

        {alertDetail ? (
          <>
            <Section title="Alert Detail">
              <KeyValueGrid
                rows={[
                  { label: 'Alert ID', value: alertDetail.id },
                  { label: 'Severity', value: alertDetail.severity },
                  { label: 'Status', value: alertDetail.status },
                  { label: 'Source', value: alertDetail.source },
                  { label: 'Rule ID', value: alertDetail.ruleId },
                  { label: 'MITRE', value: `${formatValue(alertDetail.mitreTactic)} / ${formatValue(alertDetail.mitreTechnique)}` },
                  { label: 'Timestamp', value: alertDetail.timestamp },
                  { label: 'Source IP', value: alertDetail.srcIp },
                  { label: 'Destination IP', value: alertDetail.dstIp },
                  { label: 'Description', value: alertDetail.description },
                ]}
              />
            </Section>

            <Section title="Related Context">
              <KeyValueGrid
                rows={[
                  { label: 'Asset', value: (related.asset as Record<string, unknown> | undefined)?.name || 'No linked asset' },
                  { label: 'Incident', value: (related.incident as Record<string, unknown> | undefined)?.incidentNumber || 'No linked incident' },
                  { label: 'Enrichment Status', value: alertDetail.enrichmentStatus },
                  { label: 'Recommended Action', value: alertDetail.recommendedAction },
                ]}
              />
            </Section>
          </>
        ) : null}

        {assetDetail ? (
          <>
            <Section title="Asset Detail">
              <KeyValueGrid
                rows={[
                  { label: 'Asset ID', value: assetDetail.id },
                  { label: 'Hostname', value: assetDetail.name },
                  { label: 'IP', value: assetDetail.ip },
                  { label: 'Type', value: assetDetail.type },
                  { label: 'Owner', value: assetDetail.owner },
                  { label: 'Criticality', value: assetDetail.criticality },
                  { label: 'Health', value: assetDetail.status },
                  { label: 'Last Seen', value: assetDetail.lastSeen },
                  { label: 'Parser Status', value: assetDetail.parserStatus },
                  { label: 'Onboarding', value: assetDetail.onboardingStatus },
                ]}
              />
            </Section>

            <Section title="Linked Exposure">
              <KeyValueGrid
                rows={[
                  { label: 'Alerts 24h', value: assetDetail.linkedAlertsCount },
                  { label: 'Incidents', value: assetDetail.linkedIncidentsCount },
                  { label: 'Vulnerabilities', value: assetDetail.linkedVulnerabilitiesCount },
                  { label: 'Wazuh Agent', value: (related.wazuhAgent as Record<string, unknown> | undefined)?.hostname || 'Not linked' },
                ]}
              />
            </Section>
          </>
        ) : null}

        {incidentDetail ? (
          <>
            <Section title="Incident Detail">
              <KeyValueGrid
                rows={[
                  { label: 'Incident', value: incidentDetail.incidentNumber },
                  { label: 'Severity', value: incidentDetail.severity },
                  { label: 'Status', value: incidentDetail.status },
                  { label: 'Owner', value: incidentDetail.owner },
                  { label: 'Assigned To', value: incidentDetail.assignedTo },
                  { label: 'SLA', value: incidentDetail.slaLabel },
                  { label: 'Linked Alert', value: (related.alert as Record<string, unknown> | undefined)?.title || 'No linked alert' },
                ]}
              />
            </Section>
          </>
        ) : null}

        {iocDetail ? (
          <Section title="IOC Detail">
            <KeyValueGrid
              rows={[
                { label: 'IOC', value: iocDetail.ioc },
                { label: 'Type', value: iocDetail.type },
                { label: 'Severity', value: iocDetail.severity },
                { label: 'Source', value: iocDetail.source },
                { label: 'Tags', value: iocDetail.tags },
                { label: 'Related Alerts', value: (related.alerts as Array<unknown> | undefined)?.length || 0 },
              ]}
            />
          </Section>
        ) : null}

        {timeline.length ? (
          <Section title="Timeline">
            <div className="space-y-3">
              {timeline.map((item, index) => (
                <div key={`${String(item.stage)}-${index}`} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-sm font-medium text-white">{String(item.stage || item.label || 'Stage')}</div>
                  <div className="mt-1 text-xs uppercase tracking-[0.18em] text-slate-500">{String(item.timestamp || 'Untracked')}</div>
                  {item.note ? <div className="mt-2 text-sm text-slate-300">{String(item.note)}</div> : null}
                </div>
              ))}
            </div>
          </Section>
        ) : null}

        {!alertDetail && !assetDetail && !incidentDetail && !iocDetail && selection.context ? (
          <Section title="Context Detail">
            <KeyValueGrid
              rows={Object.entries(selection.context).map(([label, value]) => ({
                label: label.replace(/_/g, ' '),
                value,
              }))}
            />
          </Section>
        ) : null}

        <RawEvidence value={rawEvidence} />
      </div>

      <div className="p-6 border-t space-y-3" style={{ borderColor: 'var(--theme-border)', backgroundColor: 'rgba(0,0,0,0.2)' }}>
        {(selection.module === 'alerts' || selection.module === 'alert-lifecycle') ? (
          <>
            <button
              className="flex w-full items-center justify-center gap-2 py-3 rounded-xl text-[10px] font-black uppercase tracking-widest transition-all shadow-lg"
              style={{ backgroundColor: 'var(--theme-primary)', color: 'var(--theme-bg)' }}
              onClick={handleStartInvestigation}
            >
              <PlayCircle className="h-3.5 w-3.5" />
              Start Investigation
            </button>
            <button
              className={`flex w-full items-center justify-center gap-2 py-3 rounded-xl border text-[10px] font-black uppercase tracking-widest transition-all ${
                safeActions.createIncident?.enabled === false ? 'cursor-not-allowed text-slate-500' : 'hover:bg-white/5'
              }`}
              style={{ backgroundColor: 'var(--theme-bg)', borderColor: 'var(--theme-border)', color: 'var(--theme-text)' }}
              disabled={safeActions.createIncident?.enabled === false}
              onClick={() => void handleCreateIncident()}
            >
              <ExternalLink className="h-3.5 w-3.5" />
              {safeActions.createIncident?.enabled === false ? safeActions.createIncident.reason || 'Workflow metadata unavailable' : 'Create / Link Incident'}
            </button>
          </>
        ) : null}

        {(selection.module === 'assets' || selection.module === 'asset-management') ? (
          <>
            <button
              className="flex w-full items-center justify-center gap-2 py-3 rounded-xl text-[10px] font-black uppercase tracking-widest transition-all shadow-lg"
              style={{ backgroundColor: 'var(--theme-primary)', color: 'var(--theme-bg)' }}
              onClick={() => onNavigate?.('alerts')}
            >
              <ExternalLink className="h-3.5 w-3.5" />
              Pivot To Alerts
            </button>
            <button
              className="flex w-full items-center justify-center gap-2 py-3 rounded-xl border text-[10px] font-black uppercase tracking-widest hover:bg-white/5 transition-all"
              style={{ backgroundColor: 'var(--theme-bg)', borderColor: 'var(--theme-border)', color: 'var(--theme-text)' }}
              onClick={() => onNavigate?.('wazuh-endpoint-visibility')}
            >
              <ExternalLink className="h-3.5 w-3.5" />
              Pivot To Wazuh
            </button>
          </>
        ) : null}

        {selection.module === 'incidents' ? (
          <button
            className="flex w-full items-center justify-center gap-2 py-3 rounded-xl text-[10px] font-black uppercase tracking-widest transition-all shadow-lg"
            style={{ backgroundColor: 'var(--theme-primary)', color: 'var(--theme-bg)' }}
            onClick={() => onNavigate?.('incidents')}
          >
            <ExternalLink className="h-3.5 w-3.5" />
            Open Incident Workspace
          </button>
        ) : null}

        <div className="text-[10px] uppercase tracking-[0.18em] text-slate-500">
          Analyst: {currentUser?.email || 'Unknown'} · Role view: live shell context
        </div>
      </div>
    </aside>
  );
}
