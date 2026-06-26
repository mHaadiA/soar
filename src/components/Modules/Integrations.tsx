import { useEffect, useState } from 'react';
import { Network, CheckCircle, Activity, Plus, Save, Shield, Pencil, X, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import type { Integration, ShellProps } from '../../types';

type IntegrationDraft = {
  name: string;
  type: Integration['type'];
  vendor: Integration['vendor'];
  pollInterval: string;
  config: string;
  allowedHosts: string;
};

const vendorOptions: Integration['vendor'][] = ['sangfor', 'fortinet', 'qradar', 'splunk', 'cisco', 'huawei', 'microsoft', 'aws', 'azure', 'gcp', 'custom'];
const typeOptions: Integration['type'][] = ['syslog', 'edr', 'ndr', 'siem', 'firewall', 'waf', 'cloud', 'hci', 'threat_intel'];

const integrationTemplates: Record<Integration['type'], IntegrationDraft> = {
  syslog: { name: 'Sangfor EDR Syslog', type: 'syslog', vendor: 'sangfor', pollInterval: '60000', config: JSON.stringify({ vendor: 'sangfor', protocol: 'syslog', parser: 'sangfor-syslog', port: 5514, notes: 'Forward Sangfor EDR syslog here using UDP or TCP.' }, null, 2), allowedHosts: '10.0.0.10' },
  siem: { name: 'SIEM Connector', type: 'siem', vendor: 'custom', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://siem.example.com/api/events', protocol: 'api', parser: 'generic-siem-api', api_key: 'replace-me', auth_type: 'bearer', events_path: 'events' }, null, 2), allowedHosts: '' },
  edr: { name: 'EDR Connector', type: 'edr', vendor: 'microsoft', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://edr.example.com/api/v1/alerts', protocol: 'api', parser: 'generic-edr-api', api_key: 'replace-me', auth_type: 'x-api-key', events_path: 'alerts' }, null, 2), allowedHosts: '' },
  ndr: { name: 'NDR Connector', type: 'ndr', vendor: 'custom', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://ndr.example.com/api/events', protocol: 'api', parser: 'generic-ndr-api', api_key: 'replace-me', events_path: 'events' }, null, 2), allowedHosts: '' },
  firewall: { name: 'Firewall Connector', type: 'firewall', vendor: 'fortinet', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://fortigate.example.com/api/v2/monitor/log/threat', protocol: 'api', parser: 'fortinet-firewall-api', api_key: 'replace-me', auth_type: 'bearer', events_path: 'results' }, null, 2), allowedHosts: '' },
  waf: { name: 'WAF Connector', type: 'waf', vendor: 'custom', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://fortiweb.example.com/api/logs', protocol: 'api', parser: 'fortinet-waf-api', api_key: 'replace-me', events_path: 'results' }, null, 2), allowedHosts: '' },
  cloud: { name: 'Cloud Connector', type: 'cloud', vendor: 'aws', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://cloud.example.com/security/events', protocol: 'api', parser: 'cloud-security-api', api_key: 'replace-me', events_path: 'events', region: 'us-east-1' }, null, 2), allowedHosts: '' },
  hci: { name: 'HCI Connector', type: 'hci', vendor: 'sangfor', pollInterval: '60000', config: JSON.stringify({ endpoint: 'https://hci.example.com/api/security/events', protocol: 'api', parser: 'sangfor-hci-api', api_key: 'replace-me', events_path: 'events' }, null, 2), allowedHosts: '' },
  threat_intel: { name: 'Threat Intelligence Feed', type: 'threat_intel', vendor: 'custom', pollInterval: '300000', config: JSON.stringify({ endpoint: 'https://ti.example.com/indicators', protocol: 'api', parser: 'stix-misp-generic', api_key: 'replace-me', events_path: 'indicators', feed_type: 'stix' }, null, 2), allowedHosts: '' }
};

function cloneTemplate(type: Integration['type']): IntegrationDraft {
  return { ...integrationTemplates[type], config: integrationTemplates[type].config };
}

function normalizeAllowedHosts(value: string): string[] {
  return value.split(/[\n,]/).map((item) => item.trim()).filter(Boolean);
}

function stringifyAllowedHosts(value: unknown): string {
  if (Array.isArray(value)) return value.filter((item): item is string => typeof item === 'string').join('\n');
  if (typeof value === 'string') return value;
  return '';
}

function formatRelativeTime(value: Date) {
  const dm = Math.floor((Date.now() - value.getTime()) / 60000);
  if (dm < 1) return 'just now';
  if (dm < 60) return `${dm}m ago`;
  const h = Math.floor(dm / 60);
  if (h < 24) return `${h}h ago`;
  return `${Math.floor(h / 24)}d ago`;
}

function safeParseConfig(value: string): Record<string, unknown> {
  if (!value.trim()) return {};
  const parsed = JSON.parse(value);
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('Config must be a JSON object');
  return parsed as Record<string, unknown>;
}

function buildIntegrationPayload(draft: IntegrationDraft) {
  const config = safeParseConfig(draft.config);
  const allowedHosts = normalizeAllowedHosts(draft.allowedHosts);
  if (draft.type === 'syslog' || allowedHosts.length > 0) config.allowed_hosts = allowedHosts;
  return config;
}

function stripAllowedHosts(config: Record<string, unknown> | undefined): Record<string, unknown> {
  if (!config) return {};
  const { allowed_hosts: _ah, ...rest } = config;
  void _ah;
  return rest;
}

function listAllowedHosts(config: Integration['config']): string[] {
  const ah = config?.allowed_hosts;
  if (Array.isArray(ah)) return ah.filter((item): item is string => typeof item === 'string');
  if (typeof ah === 'string') return ah.split(/[\n,]/).map((item) => item.trim()).filter(Boolean);
  return [];
}

function statusBadge(status: string) {
  const cls = status === 'connected'
    ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400'
    : status === 'disconnected'
      ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
      : 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{status}</span>;
}

export default function Integrations({ onOpenDrawer, onNavigate }: ShellProps) {
  const [integrations, setIntegrations] = useState<Integration[]>([]);
  const [loading, setLoading] = useState(true);
  const [creating, setCreating] = useState(false);
  const [testingId, setTestingId] = useState('');
  const [syncingId, setSyncingId] = useState('');
  const [updatingId, setUpdatingId] = useState('');
  const [deletingId, setDeletingId] = useState('');
  const [sendingSyslogId, setSendingSyslogId] = useState('');
  const [createError, setCreateError] = useState('');
  const [createSuccess, setCreateSuccess] = useState('');
  const [testMessage, setTestMessage] = useState('');
  const [syslogMessage, setSyslogMessage] = useState('');
  const [draft, setDraft] = useState<IntegrationDraft>(cloneTemplate('syslog'));
  const [editingIntegration, setEditingIntegration] = useState<Integration | null>(null);
  const [editDraft, setEditDraft] = useState<IntegrationDraft | null>(null);
  const [editError, setEditError] = useState('');
  const [editSuccess, setEditSuccess] = useState('');

  const fetchData = async () => {
    try {
      const data = await api.getIntegrations();
      setIntegrations(data);
    } catch (error) {
      console.error('Error fetching integrations:', error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
    const interval = setInterval(fetchData, 30000);
    return () => clearInterval(interval);
  }, []);

  const active = integrations.filter((i) => i.status === 'connected').length;
  const totalEvents = integrations.reduce((sum, i) => sum + i.eventsReceived, 0);
  const averageHealth = integrations.length ? Math.round(integrations.reduce((sum, i) => sum + i.healthScore, 0) / integrations.length) : 0;

  const openIntegrationDrawer = (integration: Integration) => {
    const allowedHosts = listAllowedHosts(integration.config);
    onOpenDrawer?.({
      kind: 'packet', title: integration.name, summary: 'Inspect integration health, throughput, and response state.',
      detail: `${integration.type} · ${integration.vendor} · ${integration.status}`, module: 'integrations',
      context: {
        integration_id: integration.id, integration_name: integration.name, type: integration.type,
        vendor: integration.vendor, status: integration.status, poll_interval_ms: integration.pollInterval ?? 60000,
        events_received: integration.eventsReceived, health_score: integration.healthScore,
        last_sync: integration.lastSync.toISOString(), allowed_hosts: allowedHosts,
        has_allowed_hosts: allowedHosts.length > 0, config: integration.config ?? {}
      }
    });
  };

  const applyTemplate = (type: Integration['type']) => {
    setDraft(cloneTemplate(type)); setCreateError(''); setCreateSuccess(''); setTestMessage(''); setSyslogMessage('');
  };

  const openEditIntegration = (integration: Integration) => {
    const config = stripAllowedHosts((integration.config as Record<string, unknown> | undefined) ?? {});
    setEditingIntegration(integration);
    setEditDraft({
      name: integration.name, type: integration.type, vendor: integration.vendor,
      pollInterval: String(integration.pollInterval ?? 60000),
      config: JSON.stringify(Object.keys(config).length ? config : integration.type === 'syslog' ? { vendor: integration.vendor, port: 5514 } : { vendor: integration.vendor }, null, 2),
      allowedHosts: stringifyAllowedHosts(integration.config?.allowed_hosts)
    });
    setEditError(''); setEditSuccess('');
  };

  const handleCreateIntegration = async () => {
    setCreating(true); setCreateError(''); setCreateSuccess(''); setTestMessage(''); setSyslogMessage('');
    try {
      const parsedConfig = buildIntegrationPayload(draft);
      const created = await api.createIntegration({ name: draft.name.trim(), type: draft.type, vendor: draft.vendor, config: parsedConfig, poll_interval: Number(draft.pollInterval) || 60000 });
      setIntegrations((c) => [created, ...c.filter((item) => item.id !== created.id)]);
      setCreateSuccess(`Created ${created.name} successfully.`);
    } catch (error) {
      setCreateError(error instanceof Error ? error.message : 'Failed to create integration');
    } finally {
      setCreating(false);
    }
  };

  const handleTestIntegration = async (integration: Integration) => {
    setTestingId(integration.id); setTestMessage(''); setCreateError('');
    try {
      const result = await api.testIntegration(integration.id);
      setTestMessage(`${integration.name}: ${result.message}`);
    } catch (error) {
      setTestMessage(error instanceof Error ? error.message : 'Integration test failed');
    } finally {
      setTestingId('');
    }
  };

  const handleSyncIntegration = async (integration: Integration) => {
    setSyncingId(integration.id); setTestMessage(''); setCreateError('');
    try {
      const result = await api.syncIntegration(integration.id);
      setTestMessage(`${integration.name}: ${result.message}`);
      await fetchData();
    } catch (error) {
      setTestMessage(error instanceof Error ? error.message : 'Manual sync failed');
    } finally {
      setSyncingId('');
    }
  };

  const handleUpdateIntegration = async () => {
    if (!editingIntegration || !editDraft) return;
    setUpdatingId(editingIntegration.id); setEditError(''); setEditSuccess('');
    try {
      const parsedConfig = buildIntegrationPayload(editDraft);
      const updated = await api.updateIntegration(editingIntegration.id, { name: editDraft.name.trim(), type: editDraft.type, vendor: editDraft.vendor, config: parsedConfig, poll_interval: Number(editDraft.pollInterval) || 60000 });
      setIntegrations((c) => c.map((item) => item.id === updated.id ? updated : item));
      setEditSuccess(`Updated ${updated.name} successfully.`);
      setEditingIntegration(null); setEditDraft(null);
    } catch (error) {
      setEditError(error instanceof Error ? error.message : 'Failed to update integration');
    } finally {
      setUpdatingId('');
    }
  };

  const handleTemplateTypeChange = (value: Integration['type']) => {
    setDraft(cloneTemplate(value)); setCreateError(''); setCreateSuccess(''); setTestMessage(''); setSyslogMessage('');
  };

  const handleDeleteIntegration = async (integration: Integration) => {
    if (!window.confirm(`Delete integration "${integration.name}"? This cannot be undone.`)) return;
    setDeletingId(integration.id); setCreateError(''); setCreateSuccess(''); setTestMessage(''); setSyslogMessage('');
    try {
      await api.deleteIntegration(integration.id);
      setIntegrations((c) => c.filter((item) => item.id !== integration.id));
      if (editingIntegration?.id === integration.id) { setEditingIntegration(null); setEditDraft(null); }
    } catch (error) {
      setCreateError(error instanceof Error ? error.message : 'Failed to delete integration');
    } finally {
      setDeletingId('');
    }
  };

  const handleSendTestSyslog = async (integration: Integration) => {
    setSendingSyslogId(integration.id); setSyslogMessage(''); setTestMessage(''); setCreateError('');
    try {
      const result = await api.sendTestSyslog(integration.id);
      setSyslogMessage(`${integration.name}: ${result.message}`);
      if (result.event) {
        const event = result.event;
        onOpenDrawer?.({
          kind: 'packet', title: 'Synthetic syslog event', summary: 'Inspect the event injected by the test syslog action.',
          detail: `${String(event.type ?? 'Syslog Event')} · ${String(event.source ?? 'syslog')} · ${String(event.severity ?? 'informational')}`,
          module: 'alerts',
          context: {
            event_id: String(event.id ?? ''), integration_name: integration.name, source: String(event.source ?? 'syslog'),
            destination: String(event.destination ?? 'cybersoc'), severity: String(event.severity ?? 'informational'),
            status: String(event.status ?? 'active'), timestamp: String(event.timestamp ?? ''),
            type: String(event.type ?? 'Syslog Event'), description: String(event.description ?? ''),
            raw_data: typeof event.raw_data === 'string' ? event.raw_data : JSON.stringify(event.raw_data ?? {})
          }
        });
      }
      await fetchData();
    } catch (error) {
      setSyslogMessage(error instanceof Error ? error.message : 'Synthetic syslog event failed');
    } finally {
      setSendingSyslogId('');
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';
  const inputCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const selectCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const labelCls = 'text-[10px] font-semibold uppercase tracking-widest text-soc-border-light';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Integrations</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Centralized integration management for security tools, event throughput, and syslog readiness.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Add integration', summary: 'Open the integration onboarding drawer.', detail: 'Stage a new connection.', module: 'integrations' })}
        >
          <Plus className="h-3.5 w-3.5" /> Add Integration
        </button>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total', value: integrations.length, icon: Network, accent: 'text-soc-blue' },
          { label: 'Active', value: active, icon: CheckCircle, accent: 'text-emerald-400' },
          { label: 'Events', value: totalEvents.toLocaleString(), icon: Activity, accent: 'text-soc-amber' },
          { label: 'Health', value: `${averageHealth}%`, icon: Shield, accent: 'text-soc-red' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <div key={stat.label} className={`${card} p-4`}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </div>
          );
        })}
      </div>

      {/* Edit modal */}
      {editingIntegration && editDraft && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-soc-base/80 px-4 backdrop-blur-sm">
          <div className="w-full max-w-3xl rounded-lg border border-soc-border bg-soc-surface p-6 shadow-[0_20px_60px_rgba(0,0,0,0.6)]">
            <div className="mb-4 flex items-start justify-between gap-4">
              <div>
                <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-blue">Edit integration</div>
                <h3 className="mt-1 text-lg font-semibold text-soc-text">{editingIntegration.name}</h3>
              </div>
              <button className="rounded-lg border border-soc-border p-1.5 text-soc-text-dim transition hover:bg-soc-container hover:text-soc-text" onClick={() => { setEditingIntegration(null); setEditDraft(null); }}>
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              <label className="space-y-1"><span className={labelCls}>Name</span><input className={inputCls} value={editDraft.name} onChange={(e) => setEditDraft((v) => v ? { ...v, name: e.target.value } : v)} /></label>
              <label className="space-y-1"><span className={labelCls}>Vendor</span><select className={selectCls} value={editDraft.vendor} onChange={(e) => setEditDraft((v) => v ? { ...v, vendor: e.target.value as Integration['vendor'] } : v)}>{vendorOptions.map((v) => <option key={v} value={v}>{v}</option>)}</select></label>
              <label className="space-y-1"><span className={labelCls}>Type</span><select className={selectCls} value={editDraft.type} onChange={(e) => setEditDraft((v) => v ? { ...v, type: e.target.value as Integration['type'] } : v)}>{typeOptions.map((t) => <option key={t} value={t}>{t}</option>)}</select></label>
              <label className="space-y-1"><span className={labelCls}>Poll Interval ms</span><input type="number" min="10000" step="1000" className={inputCls} value={editDraft.pollInterval} onChange={(e) => setEditDraft((v) => v ? { ...v, pollInterval: e.target.value } : v)} /></label>
            </div>
            <div className="mt-3 space-y-1">
              <span className={labelCls}>Config JSON</span>
              <textarea value={editDraft.config} onChange={(e) => setEditDraft((v) => v ? { ...v, config: e.target.value } : v)} rows={8} className="w-full rounded-lg border border-soc-border bg-soc-container px-3 py-2 font-soc-mono text-xs text-soc-text outline-none transition focus:border-soc-blue/60" />
            </div>
            {editDraft.type === 'syslog' && (
              <div className="mt-3 space-y-1">
                <span className={labelCls}>Allowed hosts (comma or newline separated)</span>
                <textarea value={editDraft.allowedHosts} onChange={(e) => setEditDraft((v) => v ? { ...v, allowedHosts: e.target.value } : v)} rows={3} className="w-full rounded-lg border border-soc-border bg-soc-container px-3 py-2 font-soc-mono text-xs text-soc-text outline-none transition focus:border-soc-blue/60" placeholder="10.0.0.10" />
              </div>
            )}
            {editError && <div className="mt-3 rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{editError}</div>}
            {editSuccess && <div className="mt-3 rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{editSuccess}</div>}
            <div className="mt-4 flex justify-end gap-2">
              <button className="flex h-9 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-4 text-sm font-medium text-soc-text transition hover:bg-soc-container-high" onClick={() => { setEditingIntegration(null); setEditDraft(null); }}>Cancel</button>
              <button className="flex h-9 items-center gap-1.5 rounded-lg bg-soc-blue px-4 text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60" disabled={!!updatingId} onClick={() => void handleUpdateIntegration()}>
                <Pencil className="h-3.5 w-3.5" />
                {updatingId === editingIntegration.id ? 'Saving…' : 'Save changes'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Integrations grid + create form */}
      <div className="grid gap-4 xl:grid-cols-[1.25fr_0.75fr]">
        {/* Integration cards */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div>
              <div className="text-sm font-semibold text-soc-text">Connected Integrations</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click an integration for health, throughput, and sync details</div>
            </div>
            <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('settings')}>Settings</button>
          </div>
          {loading ? (
            <div className="rounded-lg border border-soc-border bg-soc-surface p-6 text-center text-sm text-soc-border-light">Loading integrations…</div>
          ) : integrations.length === 0 ? (
            <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-6 text-center text-sm text-soc-border-light">No integrations configured. Create one using the form →</div>
          ) : (
            <div className="grid gap-3 lg:grid-cols-2">
              {integrations.map((integration) => (
                <div
                  key={integration.id}
                  className="cursor-pointer rounded-lg border border-soc-border bg-soc-surface p-4 transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  role="button" tabIndex={0}
                  onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); openIntegrationDrawer(integration); } }}
                  onClick={() => openIntegrationDrawer(integration)}
                >
                  <div className="mb-3 flex items-start justify-between gap-3">
                    <div>
                      <div className="text-sm font-semibold text-soc-text">{integration.name}</div>
                      <div className="text-xs capitalize text-soc-text-dim">{integration.type} · {integration.vendor}</div>
                    </div>
                    <div className="flex flex-col items-end gap-1.5">
                      {statusBadge(integration.status)}
                      {integration.type === 'syslog' && (
                        <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold ${integration.eventsReceived > 0 ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400' : 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'}`}>
                          {integration.eventsReceived > 0 ? 'Receiving syslog' : 'Awaiting first event'}
                        </span>
                      )}
                    </div>
                  </div>
                  <div className="mb-3 flex gap-3 font-soc-mono text-[10px] text-soc-border-light">
                    <span>{integration.eventsReceived.toLocaleString()} events</span>
                    <span>{Math.round((integration.pollInterval ?? 60000) / 1000)}s poll</span>
                    <span>{formatRelativeTime(integration.lastSync)}</span>
                  </div>
                  <div className="mb-3 grid grid-cols-2 gap-2">
                    <div className="rounded-lg border border-soc-border bg-soc-container p-2">
                      <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Events</div>
                      <div className="mt-1 text-base font-semibold text-soc-text">{integration.eventsReceived.toLocaleString()}</div>
                    </div>
                    <div className="rounded-lg border border-soc-border bg-soc-container p-2">
                      <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Health</div>
                      <div className="mt-1 text-base font-semibold text-soc-text">{integration.healthScore}%</div>
                    </div>
                  </div>
                  <div className="flex flex-wrap gap-1.5">
                    <button type="button" className="rounded border border-soc-border bg-soc-container px-2 py-1 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                      onClick={(e) => { e.stopPropagation(); void handleTestIntegration(integration); }}>
                      {testingId === integration.id ? 'Testing…' : 'Test'}
                    </button>
                    {integration.type === 'syslog' ? (
                      <button type="button" className="rounded border border-soc-blue/20 bg-soc-blue/10 px-2 py-1 text-[10px] font-semibold text-soc-blue transition hover:bg-soc-blue/15"
                        onClick={(e) => { e.stopPropagation(); void handleSendTestSyslog(integration); }}>
                        {sendingSyslogId === integration.id ? 'Sending…' : 'Test syslog'}
                      </button>
                    ) : (
                      <button type="button" className="rounded border border-emerald-400/20 bg-emerald-400/10 px-2 py-1 text-[10px] font-semibold text-emerald-400 transition hover:bg-emerald-400/15"
                        onClick={(e) => { e.stopPropagation(); void handleSyncIntegration(integration); }}>
                        {syncingId === integration.id ? 'Syncing…' : 'Sync'}
                      </button>
                    )}
                    <button type="button" className="rounded border border-soc-border bg-soc-container px-2 py-1 text-[10px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                      onClick={(e) => { e.stopPropagation(); openEditIntegration(integration); }}>Edit</button>
                    <button type="button" className="rounded border border-soc-red/20 bg-soc-red/10 px-2 py-1 text-[10px] font-semibold text-soc-red transition hover:bg-soc-red/15"
                      onClick={(e) => { e.stopPropagation(); void handleDeleteIntegration(integration); }}>
                      {deletingId === integration.id ? 'Deleting…' : 'Delete'}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Create form + workflow */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 rounded-lg border border-soc-blue/20 bg-soc-blue/5 p-3 text-xs text-soc-text-dim">
              <div className="mb-1 font-semibold text-soc-blue">Supported fabric</div>
              Sangfor EDR/NDR/HCI/Cloud, Fortinet, QRadar, Splunk, Cisco, Huawei SDN, Microsoft, AWS/Azure/GCP, and custom tools through syslog, API, webhook, HEC, CEF, LEEF, and STIX-style feeds.
            </div>
            <div className="mb-3 flex items-center justify-between">
              <div>
                <div className="text-sm font-semibold text-soc-text">Create Integration</div>
                <div className="mt-0.5 text-xs text-soc-text-dim">Add Sangfor syslog, SIEM, EDR, or firewall connectors</div>
              </div>
              <Shield className="h-4 w-4 text-soc-blue" />
            </div>
            <div className="space-y-3">
              <div className="grid gap-2 sm:grid-cols-2">
                <label className="space-y-1"><span className={labelCls}>Name</span><input className={inputCls} value={draft.name} onChange={(e) => setDraft((v) => ({ ...v, name: e.target.value }))} placeholder="Sangfor EDR Syslog" /></label>
                <label className="space-y-1"><span className={labelCls}>Vendor</span><select className={selectCls} value={draft.vendor} onChange={(e) => setDraft((v) => ({ ...v, vendor: e.target.value as Integration['vendor'] }))}>{vendorOptions.map((v) => <option key={v} value={v}>{v}</option>)}</select></label>
                <label className="space-y-1"><span className={labelCls}>Type</span><select className={selectCls} value={draft.type} onChange={(e) => handleTemplateTypeChange(e.target.value as Integration['type'])}>{typeOptions.map((t) => <option key={t} value={t}>{t}</option>)}</select></label>
                <label className="space-y-1"><span className={labelCls}>Poll Interval ms</span><input type="number" min="10000" step="1000" className={inputCls} value={draft.pollInterval} onChange={(e) => setDraft((v) => ({ ...v, pollInterval: e.target.value }))} /></label>
              </div>
              <div className="space-y-1">
                <div className="flex items-center justify-between">
                  <span className={labelCls}>Config JSON</span>
                  <span className="text-[10px] text-soc-border-light">{draft.type === 'syslog' ? 'Receiver on port 5514' : 'Edit the raw payload'}</span>
                </div>
                <textarea value={draft.config} onChange={(e) => setDraft((v) => ({ ...v, config: e.target.value }))} rows={8} className="w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 font-soc-mono text-xs text-soc-text outline-none transition focus:border-soc-blue/60" />
              </div>
              {draft.type === 'syslog' && (
                <div className="space-y-1">
                  <span className={labelCls}>Allowed hosts</span>
                  <textarea value={draft.allowedHosts} onChange={(e) => setDraft((v) => ({ ...v, allowedHosts: e.target.value }))} rows={2} className="w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 font-soc-mono text-xs text-soc-text outline-none transition focus:border-soc-blue/60" placeholder="10.0.0.10" />
                </div>
              )}
              <div className="flex flex-wrap gap-1">
                {typeOptions.map((type) => (
                  <button key={type} type="button" className={`rounded border px-2 py-0.5 text-[10px] font-semibold transition ${draft.type === type ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue' : 'border-soc-border bg-soc-surface text-soc-text-dim hover:bg-soc-container-high'}`} onClick={() => applyTemplate(type)}>{type}</button>
                ))}
              </div>
              {createError && <div className="rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{createError}</div>}
              {createSuccess && <div className="rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{createSuccess}</div>}
              {testMessage && <div className="rounded-lg border border-soc-blue/20 bg-soc-blue/5 px-3 py-2 text-sm text-soc-blue">{testMessage}</div>}
              <button className="flex h-9 w-full items-center justify-center gap-1.5 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60" disabled={creating} onClick={() => void handleCreateIntegration()}>
                <Save className="h-3.5 w-3.5" />
                {creating ? 'Creating…' : 'Create integration'}
              </button>
            </div>
          </div>

          {/* Workflow */}
          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Workflow Actions</div>
              <Plus className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="space-y-1.5">
              {[
                { label: 'Open settings', action: () => onNavigate?.('settings') },
                { label: 'Open reports', action: () => onNavigate?.('reports') }
              ].map((item) => (
                <button key={item.label} className="flex h-9 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={item.action}>
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>

          {/* Staleness */}
          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Staleness & Health</div>
            <div className="space-y-2">
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Coverage</div>
                <div className="mt-1 text-sm text-soc-text">{integrations.length ? `${integrations.length} tools connected` : 'Waiting for telemetry'}</div>
              </div>
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Health</div>
                <div className="mt-1 text-sm text-soc-text">{averageHealth ? `${averageHealth}% average` : 'No health data yet'}</div>
              </div>
            </div>
          </div>

          {(testMessage || syslogMessage) && (
            <div className={`${card} p-4`}>
              <div className="mb-2 text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Latest action result</div>
              {testMessage && <div className="rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text">{testMessage}</div>}
              {syslogMessage && <div className="mt-2 rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{syslogMessage}</div>}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
