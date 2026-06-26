import { useEffect, useState } from 'react';
import { Network, CheckCircle, Activity, ArrowRight, Sparkles, Plus, Save, Shield, Pencil, X } from 'lucide-react';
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

const integrationTemplates: Partial<Record<Integration['type'], IntegrationDraft>> = {
  syslog: {
    name: 'Sangfor EDR Syslog',
    type: 'syslog',
    vendor: 'sangfor',
    pollInterval: '60000',
    config: JSON.stringify(
      {
        vendor: 'sangfor',
        protocol: 'syslog',
        parser: 'sangfor-syslog',
        port: 5514,
        notes: 'Forward Sangfor EDR syslog here using UDP or TCP.'
      },
      null,
      2
    ),
    allowedHosts: '10.0.0.10'
  },
  siem: {
    name: 'SIEM Connector',
    type: 'siem',
    vendor: 'custom',
    pollInterval: '60000',
    config: JSON.stringify(
      {
        endpoint: 'https://siem.example.com/api/events',
        protocol: 'api',
        parser: 'generic-siem-api',
        api_key: 'replace-me',
        auth_type: 'bearer',
        events_path: 'events'
      },
      null,
      2
    ),
    allowedHosts: ''
  },
  edr: {
    name: 'EDR Connector',
    type: 'edr',
    vendor: 'microsoft',
    pollInterval: '60000',
    config: JSON.stringify(
      {
        endpoint: 'https://edr.example.com/api/v1/alerts',
        protocol: 'api',
        parser: 'generic-edr-api',
        api_key: 'replace-me',
        auth_type: 'x-api-key',
        events_path: 'alerts'
      },
      null,
      2
    ),
    allowedHosts: ''
  },
  ndr: {
    name: 'NDR Connector',
    type: 'ndr',
    vendor: 'custom',
    pollInterval: '60000',
    config: JSON.stringify(
      {
        endpoint: 'https://ndr.example.com/api/events',
        protocol: 'api',
        parser: 'generic-ndr-api',
        api_key: 'replace-me',
        events_path: 'events'
      },
      null,
      2
    ),
    allowedHosts: ''
  },
  firewall: {
    name: 'Firewall Connector',
    type: 'firewall',
    vendor: 'fortinet',
    pollInterval: '60000',
    config: JSON.stringify(
      {
        endpoint: 'https://fortigate.example.com/api/v2/monitor/log/threat',
        protocol: 'api',
        parser: 'fortinet-firewall-api',
        api_key: 'replace-me',
        auth_type: 'bearer',
        events_path: 'results'
      },
      null,
      2
    ),
    allowedHosts: ''
  },
  waf: {
    name: 'WAF Connector',
    type: 'waf',
    vendor: 'custom',
    pollInterval: '60000',
    config: JSON.stringify({ endpoint: 'https://fortiweb.example.com/api/logs', protocol: 'api', parser: 'fortinet-waf-api', api_key: 'replace-me', events_path: 'results' }, null, 2),
    allowedHosts: ''
  },
  cloud: {
    name: 'Cloud Connector',
    type: 'cloud',
    vendor: 'aws',
    pollInterval: '60000',
    config: JSON.stringify({ endpoint: 'https://cloud.example.com/security/events', protocol: 'api', parser: 'cloud-security-api', api_key: 'replace-me', events_path: 'events', region: 'us-east-1' }, null, 2),
    allowedHosts: ''
  },
  hci: {
    name: 'HCI Connector',
    type: 'hci',
    vendor: 'sangfor',
    pollInterval: '60000',
    config: JSON.stringify({ endpoint: 'https://hci.example.com/api/security/events', protocol: 'api', parser: 'sangfor-hci-api', api_key: 'replace-me', events_path: 'events' }, null, 2),
    allowedHosts: ''
  },
  threat_intel: {
    name: 'Threat Intelligence Feed',
    type: 'threat_intel',
    vendor: 'custom',
    pollInterval: '300000',
    config: JSON.stringify({ endpoint: 'https://ti.example.com/indicators', protocol: 'api', parser: 'stix-misp-generic', api_key: 'replace-me', events_path: 'indicators', feed_type: 'stix' }, null, 2),
    allowedHosts: ''
  }
};


const getIntegrationTemplate = (type: Integration['type']): IntegrationDraft => {
  return integrationTemplates[type] ?? {
    name: 'Custom Integration',
    type,
    vendor: 'custom',
    pollInterval: 'Manual',
    config: 'Configure this integration from Settings / Integrations.',
    allowedHosts: 'Restrict to approved source IPs and service accounts.',
  };
};



function cloneTemplate(type: Integration['type']): IntegrationDraft {
  return {
    ...getIntegrationTemplate(type),
    config: getIntegrationTemplate(type).config
  };
}

function normalizeAllowedHosts(value: string): string[] {
  return value
    .split(/[\n,]/)
    .map((item) => item.trim())
    .filter(Boolean);
}

function stringifyAllowedHosts(value: unknown): string {
  if (Array.isArray(value)) {
    return value.filter((item): item is string => typeof item === 'string').join('\n');
  }

  if (typeof value === 'string') {
    return value;
  }

  return '';
}

function formatRelativeTime(value: Date) {
  const deltaMinutes = Math.floor((Date.now() - value.getTime()) / 60000);
  if (deltaMinutes < 1) return 'just now';
  if (deltaMinutes < 60) return `${deltaMinutes}m ago`;
  const hours = Math.floor(deltaMinutes / 60);
  if (hours < 24) return `${hours}h ago`;
  return `${Math.floor(hours / 24)}d ago`;
}

function safeParseConfig(value: string): Record<string, unknown> {
  if (!value.trim()) {
    return {};
  }

  const parsed = JSON.parse(value);
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new Error('Config must be a JSON object');
  }

  return parsed as Record<string, unknown>;
}

function buildIntegrationPayload(draft: IntegrationDraft) {
  const config = safeParseConfig(draft.config);
  const allowedHosts = normalizeAllowedHosts(draft.allowedHosts);

  if (draft.type === 'syslog' || allowedHosts.length > 0) {
    config.allowed_hosts = allowedHosts;
  }

  return config;
}

function stripAllowedHosts(config: Record<string, unknown> | undefined): Record<string, unknown> {
  if (!config) {
    return {};
  }

  const { allowed_hosts: allowedHosts, ...rest } = config;
  void allowedHosts;
  return rest;
}

function listAllowedHosts(config: Integration['config']): string[] {
  const allowedHosts = config?.allowed_hosts;
  if (Array.isArray(allowedHosts)) {
    return allowedHosts.filter((item): item is string => typeof item === 'string');
  }

  if (typeof allowedHosts === 'string') {
    return allowedHosts
      .split(/[\n,]/)
      .map((item) => item.trim())
      .filter(Boolean);
  }

  return [];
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

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';
  const active = integrations.filter((i) => i.status === 'connected').length;
  const totalEvents = integrations.reduce((sum, i) => sum + i.eventsReceived, 0);
  const averageHealth = integrations.length ? Math.round(integrations.reduce((sum, i) => sum + i.healthScore, 0) / integrations.length) : 0;

  const formatIntegrationTime = (value: Date) =>
    Number.isNaN(value.getTime()) ? 'Unknown time' : value.toLocaleString();

  const openIntegrationDrawer = (integration: Integration) => {
    const allowedHosts = listAllowedHosts(integration.config);

    onOpenDrawer?.({
      kind: 'packet',
      title: integration.name,
      summary: 'Inspect integration health, throughput, and response state.',
      detail: `${integration.type} • ${integration.vendor} • ${integration.status}`,
      module: 'integrations',
      context: {
        integration_id: integration.id,
        integration_name: integration.name,
        type: integration.type,
        vendor: integration.vendor,
        status: integration.status,
        poll_interval_ms: integration.pollInterval ?? 60000,
        events_received: integration.eventsReceived,
        health_score: integration.healthScore,
        last_sync: integration.lastSync.toISOString(),
        allowed_hosts: allowedHosts,
        has_allowed_hosts: allowedHosts.length > 0,
        config: integration.config ?? {}
      }
    });
  };

  const applyTemplate = (type: Integration['type']) => {
    setDraft(cloneTemplate(type));
    setCreateError('');
    setCreateSuccess('');
    setTestMessage('');
    setSyslogMessage('');
  };

  const openEditIntegration = (integration: Integration) => {
    const config = stripAllowedHosts((integration.config as Record<string, unknown> | undefined) ?? {});
    setEditingIntegration(integration);
    setEditDraft({
      name: integration.name,
      type: integration.type,
      vendor: integration.vendor,
      pollInterval: String(integration.pollInterval ?? 60000),
      config: JSON.stringify(
        Object.keys(config).length
          ? config
          : integration.type === 'syslog'
            ? { vendor: integration.vendor, port: 5514, notes: 'Forward Sangfor EDR syslog here using UDP or TCP.' }
            : { vendor: integration.vendor },
        null,
        2
      ),
      allowedHosts: stringifyAllowedHosts(integration.config?.allowed_hosts)
    });
    setEditError('');
    setEditSuccess('');
  };

  const handleCreateIntegration = async () => {
    setCreating(true);
    setCreateError('');
    setCreateSuccess('');
    setTestMessage('');
    setSyslogMessage('');

    try {
      const parsedConfig = buildIntegrationPayload(draft);
      const created = await api.createIntegration({
        name: draft.name.trim(),
        type: draft.type,
        vendor: draft.vendor,
        config: parsedConfig,
        poll_interval: Number(draft.pollInterval) || 60000
      });

      setIntegrations((current) => [created, ...current.filter((item) => item.id !== created.id)]);
      setCreateSuccess(`Created ${created.name} successfully.`);
    } catch (error) {
      setCreateError(error instanceof Error ? error.message : 'Failed to create integration');
    } finally {
      setCreating(false);
    }
  };

  const handleTestIntegration = async (integration: Integration) => {
    setTestingId(integration.id);
    setTestMessage('');
    setCreateError('');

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
    setSyncingId(integration.id);
    setTestMessage('');
    setCreateError('');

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
    if (!editingIntegration || !editDraft) {
      return;
    }

    setUpdatingId(editingIntegration.id);
    setEditError('');
    setEditSuccess('');

    try {
      const parsedConfig = buildIntegrationPayload(editDraft);
      const updated = await api.updateIntegration(editingIntegration.id, {
        name: editDraft.name.trim(),
        type: editDraft.type,
        vendor: editDraft.vendor,
        config: parsedConfig,
        poll_interval: Number(editDraft.pollInterval) || 60000
      });

      setIntegrations((current) => current.map((item) => (item.id === updated.id ? updated : item)));
      setEditSuccess(`Updated ${updated.name} successfully.`);
      setEditingIntegration(null);
      setEditDraft(null);
    } catch (error) {
      setEditError(error instanceof Error ? error.message : 'Failed to update integration');
    } finally {
      setUpdatingId('');
    }
  };

  const handleTemplateTypeChange = (value: Integration['type']) => {
    setDraft(cloneTemplate(value));
    setCreateError('');
    setCreateSuccess('');
    setTestMessage('');
    setSyslogMessage('');
  };

  const handleDeleteIntegration = async (integration: Integration) => {
    const confirmed = window.confirm(`Delete integration "${integration.name}"? This cannot be undone.`);
    if (!confirmed) {
      return;
    }

    setDeletingId(integration.id);
    setCreateError('');
    setCreateSuccess('');
    setTestMessage('');
    setSyslogMessage('');

    try {
      await api.deleteIntegration(integration.id);
      setIntegrations((current) => current.filter((item) => item.id !== integration.id));
      if (editingIntegration?.id === integration.id) {
        setEditingIntegration(null);
        setEditDraft(null);
      }
    } catch (error) {
      setCreateError(error instanceof Error ? error.message : 'Failed to delete integration');
    } finally {
      setDeletingId('');
    }
  };

  const handleSendTestSyslog = async (integration: Integration) => {
    setSendingSyslogId(integration.id);
    setSyslogMessage('');
    setTestMessage('');
    setCreateError('');

    try {
      const result = await api.sendTestSyslog(integration.id);
      setSyslogMessage(`${integration.name}: ${result.message}`);
      if (result.event) {
        const event = result.event;
        onOpenDrawer?.({
          kind: 'packet',
          title: 'Synthetic syslog event',
          summary: 'Inspect the event injected by the test syslog action.',
          detail: `${String(event.type ?? 'Syslog Event')} • ${String(event.source ?? 'syslog')} • ${String(event.severity ?? 'informational')}`,
          module: 'alerts',
          context: {
            event_id: String(event.id ?? ''),
            integration_name: integration.name,
            source: String(event.source ?? 'syslog'),
            destination: String(event.destination ?? 'cybersoc'),
            severity: String(event.severity ?? 'informational'),
            status: String(event.status ?? 'active'),
            timestamp: String(event.timestamp ?? ''),
            type: String(event.type ?? 'Syslog Event'),
            description: String(event.description ?? ''),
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

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Tool Fabric</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Security Integrations</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Centralized integration management for security tools, event throughput, and syslog readiness.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Add integration',
                summary: 'Open the integration onboarding drawer.',
                detail: 'Stage a new connection to Wazuh, MISP, TheHive, Cortex, or a custom tool.',
                module: 'integrations'
              })
            }
          >
            Add Integration
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Telemetry stream</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Syslog port 5514</span>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-4">
          {[
          { label: 'Total', value: integrations.length, icon: Network, detail: 'Connected tools.' },
          { label: 'Active', value: active, icon: CheckCircle, detail: 'Healthy integrations.' },
          { label: 'Events', value: totalEvents, icon: Activity, detail: 'Cumulative events received.' },
          { label: 'Health', value: `${averageHealth}%`, icon: Sparkles, detail: 'Average score.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: stat.label,
                  summary: stat.detail,
                  detail: 'Open integration telemetry.',
                  module: 'integrations'
                })
              }
            >
              <Icon className="mb-4 h-8 w-8 text-cyan-300" />
              <div className="text-sm text-slate-400">{stat.label}</div>
              <div className="text-3xl font-bold text-white">{stat.value}</div>
              <div className="mt-3 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-slate-400">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      {editingIntegration && editDraft && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/75 px-4 backdrop-blur-xl">
          <div className="w-full max-w-3xl rounded-[2rem] border border-white/10 bg-slate-950 p-6 shadow-[0_30px_120px_rgba(0,0,0,0.55)]">
            <div className="mb-5 flex items-start justify-between gap-4">
              <div>
                <div className="text-xs uppercase tracking-[0.3em] text-cyan-300/80">Edit integration</div>
                <h3 className="mt-2 text-2xl font-semibold text-white">{editingIntegration.name}</h3>
              </div>
              <button
                className="rounded-full border border-white/10 p-2 text-slate-300 transition hover:bg-white/5 hover:text-white"
                onClick={() => {
                  setEditingIntegration(null);
                  setEditDraft(null);
                }}
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Name</div>
                <input
                  value={editDraft.name}
                  onChange={(event) => setEditDraft((value) => (value ? { ...value, name: event.target.value } : value))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Vendor</div>
                <select
                  value={editDraft.vendor}
                  onChange={(event) => setEditDraft((value) => (value ? { ...value, vendor: event.target.value as Integration['vendor'] } : value))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  {vendorOptions.map((vendor) => <option key={vendor} value={vendor}>{vendor}</option>)}
                </select>
              </label>
            </div>

            <div className="mt-4 grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Type</div>
                <select
                  value={editDraft.type}
                  onChange={(event) => setEditDraft((value) => (value ? { ...value, type: event.target.value as Integration['type'] } : value))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  {typeOptions.map((type) => <option key={type} value={type}>{type}</option>)}
                </select>
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Poll Interval ms</div>
                <input
                  type="number"
                  min="10000"
                  step="1000"
                  value={editDraft.pollInterval}
                  onChange={(event) => setEditDraft((value) => (value ? { ...value, pollInterval: event.target.value } : value))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                />
              </label>
            </div>

              <div className="mt-4">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Config JSON</div>
                <textarea
                  value={editDraft.config}
                  onChange={(event) => setEditDraft((value) => (value ? { ...value, config: event.target.value } : value))}
                  rows={10}
                  className="w-full rounded-3xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-slate-100 outline-none transition focus:border-cyan-400/40"
                />
              </div>

              {editDraft.type === 'syslog' && (
                <label className="block">
                  <div className="mb-2 flex items-center justify-between gap-4">
                    <div className="text-xs uppercase tracking-[0.24em] text-slate-400">Allowed hosts</div>
                    <div className="text-xs text-slate-500">Comma or newline separated IPs / hostnames</div>
                  </div>
                  <textarea
                    value={editDraft.allowedHosts}
                    onChange={(event) => setEditDraft((value) => (value ? { ...value, allowedHosts: event.target.value } : value))}
                    rows={3}
                    className="w-full rounded-3xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-slate-100 outline-none transition focus:border-cyan-400/40"
                    placeholder="10.0.0.10\n10.0.0.11"
                  />
                </label>
              )}

            {editError && <div className="mt-4 rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{editError}</div>}
            {editSuccess && <div className="mt-4 rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{editSuccess}</div>}

            <div className="mt-5 flex flex-wrap justify-end gap-3">
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10"
                onClick={() => {
                  setEditingIntegration(null);
                  setEditDraft(null);
                }}
              >
                Cancel
              </button>
              <button
                className="inline-flex items-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
                disabled={!!updatingId}
                onClick={() => void handleUpdateIntegration()}
              >
                <Pencil className="h-4 w-4" />
                {updatingId === editingIntegration.id ? 'Saving...' : 'Save changes'}
              </button>
            </div>
          </div>
        </div>
      )}

      <div className="grid gap-6 xl:grid-cols-[1.25fr_0.75fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Integrations</h3>
              <p className="mt-1 text-sm text-slate-400">Click an integration for health, throughput, and sync details.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('settings')}
            >
              Open settings
            </button>
          </div>

          {loading ? (
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-8 text-center text-slate-400">Loading integrations...</div>
          ) : integrations.length === 0 ? (
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-8 text-center text-slate-400">No integrations configured</div>
          ) : (
            <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
              {integrations.map((integration) => (
                <div
                  key={integration.id}
                  className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  role="button"
                  tabIndex={0}
                  onKeyDown={(event) => {
                    if (event.key === 'Enter' || event.key === ' ') {
                      event.preventDefault();
                      openIntegrationDrawer(integration);
                    }
                  }}
                  onClick={() => openIntegrationDrawer(integration)}
                >
                  <div className="mb-4 flex items-start justify-between gap-4">
                    <div>
                      <h4 className="text-lg font-semibold text-white">{integration.name}</h4>
                      <p className="text-sm capitalize text-slate-400">
                        {integration.type} • {integration.vendor}
                      </p>
                    </div>
                    <div className="flex flex-col items-end gap-2">
                      <span
                        className={`rounded-full px-3 py-1 text-xs font-medium ${
                          integration.status === 'connected'
                            ? 'bg-emerald-500/10 text-emerald-300'
                            : integration.status === 'disconnected'
                              ? 'bg-rose-500/10 text-rose-300'
                              : 'bg-amber-500/10 text-amber-300'
                        }`}
                      >
                        {integration.status.toUpperCase()}
                      </span>
                      {integration.type === 'syslog' && (
                        <div className="text-right">
                          <span
                            className={`rounded-full border px-3 py-1 text-[11px] uppercase tracking-[0.18em] ${
                              integration.eventsReceived > 0
                                ? 'border-emerald-400/20 bg-emerald-400/10 text-emerald-200'
                                : 'border-amber-400/20 bg-amber-400/10 text-amber-200'
                            }`}
                          >
                            {integration.eventsReceived > 0 ? 'Receiving Sangfor syslog' : 'Awaiting first event'}
                          </span>
                          <div className="mt-2 text-[11px] uppercase tracking-[0.18em] text-slate-500">
                            Last event {integration.eventsReceived > 0 ? formatIntegrationTime(integration.lastSync) : 'not yet'}
                          </div>
                        </div>
                      )}
                    </div>
                  </div>

                  <div className="mb-4 flex flex-wrap gap-2 text-[11px] uppercase tracking-[0.18em] text-slate-500">
                    <span>{integration.eventsReceived.toLocaleString()} events</span>
                    <span>{Math.round((integration.pollInterval ?? 60000) / 1000)}s poll</span>
                    <span>{formatRelativeTime(integration.lastSync)}</span>
                  </div>

                  <div className="grid grid-cols-2 gap-3">
                    <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-3">
                      <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Events</div>
                      <div className="mt-2 text-xl font-semibold text-white">{integration.eventsReceived.toLocaleString()}</div>
                    </div>
                    <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-3">
                      <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Health</div>
                      <div className="mt-2 text-xl font-semibold text-white">{integration.healthScore}%</div>
                    </div>
                  </div>

                  <div className="mt-4 flex items-center justify-between text-sm">
                    <span className="text-slate-400">Last Sync</span>
                    <span className="text-white">{integration.lastSync.toLocaleTimeString()}</span>
                  </div>
                  <div className="mt-4 flex flex-wrap gap-2">
                    <button
                      type="button"
                      className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                      onClick={(event) => {
                        event.stopPropagation();
                        void handleTestIntegration(integration);
                      }}
                    >
                      {testingId === integration.id ? 'Testing...' : 'Test connection'}
                    </button>
                    {integration.type === 'syslog' && (
                      <button
                        type="button"
                        className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-cyan-100 transition hover:bg-cyan-400/20"
                        onClick={(event) => {
                          event.stopPropagation();
                          void handleSendTestSyslog(integration);
                        }}
                      >
                        {sendingSyslogId === integration.id ? 'Sending...' : 'Send test syslog'}
                      </button>
                    )}
                    {integration.type !== 'syslog' && (
                      <button
                        type="button"
                        className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-emerald-100 transition hover:bg-emerald-400/20"
                        onClick={(event) => {
                          event.stopPropagation();
                          void handleSyncIntegration(integration);
                        }}
                      >
                        {syncingId === integration.id ? 'Syncing...' : 'Manual sync'}
                      </button>
                    )}
                    <button
                      type="button"
                      className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                      onClick={(event) => {
                        event.stopPropagation();
                        openEditIntegration(integration);
                      }}
                    >
                      Edit
                    </button>
                    <button
                      type="button"
                      className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                      onClick={(event) => {
                        event.stopPropagation();
                        onOpenDrawer?.({
                          kind: 'approval',
                          title: `Review ${integration.name}`,
                          summary: 'Open the integration approval drawer.',
                          detail: `${integration.type} • ${integration.vendor} • ${integration.status}`,
                          module: 'integrations'
                        });
                      }}
                    >
                      Review
                    </button>
                    <button
                      type="button"
                      className="rounded-full border border-rose-400/20 bg-rose-400/10 px-3 py-2 text-xs uppercase tracking-[0.18em] text-rose-200 transition hover:bg-rose-400/20"
                      onClick={(event) => {
                        event.stopPropagation();
                        void handleDeleteIntegration(integration);
                      }}
                    >
                      {deletingId === integration.id ? 'Deleting...' : 'Delete'}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 rounded-3xl border border-cyan-400/20 bg-cyan-400/10 p-4">
              <div className="text-xs uppercase tracking-[0.24em] text-cyan-200">Supported fabric</div>
              <div className="mt-2 text-sm leading-6 text-slate-200">
                Sangfor EDR/NDR/HCI/Cloud, Fortinet FortiGate/FortiWeb/FortiAnalyzer, QRadar, Splunk, Cisco, Huawei SDN/FabricInsight,
                Microsoft, AWS, Azure, GCP, and custom tools through syslog, API, webhook, HEC, CEF, LEEF, and STIX-style feeds.
              </div>
            </div>
            <div className="mb-5 flex items-center justify-between gap-4">
              <div>
                <h3 className="text-xl font-semibold text-white">Create Integration</h3>
                <p className="mt-1 text-sm text-slate-400">Add Sangfor syslog, SIEM, EDR, or firewall connectors from the UI.</p>
              </div>
              <Shield className="h-5 w-5 text-cyan-300" />
            </div>

            <div className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <label className="block">
                  <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Name</div>
                  <input
                    value={draft.name}
                    onChange={(event) => setDraft((value) => ({ ...value, name: event.target.value }))}
                    className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition placeholder:text-slate-500 focus:border-cyan-400/40"
                    placeholder="Sangfor EDR Syslog"
                  />
                </label>
                <label className="block">
                  <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Vendor</div>
                  <select
                    value={draft.vendor}
                    onChange={(event) => setDraft((value) => ({ ...value, vendor: event.target.value as Integration['vendor'] }))}
                    className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  >
                    {vendorOptions.map((vendor) => <option key={vendor} value={vendor}>{vendor}</option>)}
                  </select>
                </label>
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <label className="block">
                  <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Type</div>
                  <select
                    value={draft.type}
                    onChange={(event) => handleTemplateTypeChange(event.target.value as Integration['type'])}
                    className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  >
                    {typeOptions.map((type) => <option key={type} value={type}>{type}</option>)}
                  </select>
                </label>
                <label className="block">
                  <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Poll Interval ms</div>
                  <input
                    type="number"
                    min="10000"
                    step="1000"
                    value={draft.pollInterval}
                    onChange={(event) => setDraft((value) => ({ ...value, pollInterval: event.target.value }))}
                    className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  />
                </label>
              </div>

              <div>
                <div className="mb-2 flex items-center justify-between">
                  <div className="text-xs uppercase tracking-[0.24em] text-slate-400">Config JSON</div>
                  <div className="text-xs text-slate-500">
                    {draft.type === 'syslog' ? 'Receiver on port 5514' : 'Edit the raw payload for the chosen connector'}
                  </div>
                </div>
                <textarea
                  value={draft.config}
                  onChange={(event) => setDraft((value) => ({ ...value, config: event.target.value }))}
                  rows={10}
                  className="w-full rounded-3xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-slate-100 outline-none transition focus:border-cyan-400/40"
                />
              </div>

              {draft.type === 'syslog' && (
                <label className="block">
                  <div className="mb-2 flex items-center justify-between gap-4">
                    <div className="text-xs uppercase tracking-[0.24em] text-slate-400">Allowed hosts</div>
                    <div className="text-xs text-slate-500">Comma or newline separated IPs / hostnames</div>
                  </div>
                  <textarea
                    value={draft.allowedHosts}
                    onChange={(event) => setDraft((value) => ({ ...value, allowedHosts: event.target.value }))}
                    rows={3}
                    className="w-full rounded-3xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-slate-100 outline-none transition focus:border-cyan-400/40"
                    placeholder="10.0.0.10\n10.0.0.11"
                  />
                </label>
              )}

              <div className="flex flex-wrap gap-2">
                {typeOptions.map((type) => (
                  <button
                    key={type}
                    type="button"
                    className="rounded-full border border-white/10 bg-white/5 px-3 py-2 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                    onClick={() => applyTemplate(type)}
                  >
                    {type}
                  </button>
                ))}
              </div>

              {createError && (
                <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{createError}</div>
              )}
              {createSuccess && (
                <div className="rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{createSuccess}</div>
              )}
              {testMessage && (
                <div className="rounded-2xl border border-cyan-400/20 bg-cyan-400/10 px-4 py-3 text-sm text-cyan-100">{testMessage}</div>
              )}

              <button
                className="inline-flex w-full items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
                disabled={creating}
                onClick={() => void handleCreateIntegration()}
              >
                <Save className="h-4 w-4" />
                {creating ? 'Creating...' : 'Create integration'}
              </button>
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Workflow Actions</h3>
                <p className="mt-1 text-sm text-slate-400">Common integration control paths.</p>
              </div>
              <Plus className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Open settings', action: () => onNavigate?.('settings') },
                { label: 'Open reports', action: () => onNavigate?.('reports') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={item.action}
                >
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">Open module</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>

          <div className={panel}>
            <h3 className="text-xl font-semibold text-white">Staleness & Health</h3>
            <p className="mt-2 text-sm leading-6 text-slate-400">
              Integration telemetry is shown truthfully. Missing or stale tools are not hidden.
            </p>
            <div className="mt-4 space-y-3">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Coverage</div>
                <div className="mt-2 text-lg font-semibold text-white">
                  {integrations.length ? `${integrations.length} tools connected` : 'Waiting for telemetry'}
                </div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Health</div>
                <div className="mt-2 text-lg font-semibold text-white">{averageHealth ? `${averageHealth}% average` : 'No health data yet'}</div>
              </div>
            </div>
          </div>
        </div>

        {(testMessage || syslogMessage) && (
          <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
            <div className="mb-3 text-xs uppercase tracking-[0.24em] text-slate-400">Latest action result</div>
            {testMessage && <div className="rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-slate-200">{testMessage}</div>}
            {syslogMessage && <div className="mt-3 rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{syslogMessage}</div>}
          </div>
        )}
      </div>
    </div>
  );
}
