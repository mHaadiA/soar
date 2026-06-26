import { Shield, Lock, CheckCircle, XCircle, AlertTriangle, Plus, ChevronRight } from 'lucide-react';
import { useState, useEffect, useCallback, type FormEvent } from 'react';
import { api } from '../../services/api';
import FormModal, { Field, TextField, SelectField, CheckboxField } from './FormModal';
import type { ZeroTrustPolicy, ZeroTrustDevice, ShellProps } from '../../types';

function trustColor(score: number) {
  return score >= 90 ? 'text-emerald-400' : score >= 70 ? 'text-soc-amber' : 'text-soc-red';
}

function StatusIcon({ status }: { status?: string }) {
  if (status === 'active') return <CheckCircle className="h-4 w-4 text-emerald-400" />;
  if (status === 'suspended') return <AlertTriangle className="h-4 w-4 text-soc-amber" />;
  if (status === 'revoked') return <XCircle className="h-4 w-4 text-soc-red" />;
  return null;
}

export default function ZeroTrust({ onOpenDrawer, onNavigate }: ShellProps) {
  const [policies, setPolicies] = useState<ZeroTrustPolicy[]>([]);
  const [devices, setDevices] = useState<ZeroTrustDevice[]>([]);
  const [showCreate, setShowCreate] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const emptyForm = { name: '', description: '', policyType: 'user' as ZeroTrustPolicy['policyType'], trustScoreThreshold: '70', enabled: true };
  const [form, setForm] = useState(emptyForm);

  const loadData = useCallback(
    () =>
      api.getZeroTrust()
        .then(({ policies: p, devices: d }) => { setPolicies(p); setDevices(d); })
        .catch(() => { setPolicies([]); setDevices([]); }),
    []
  );

  useEffect(() => { void loadData(); }, [loadData]);

  const submitCreate = async (event: FormEvent) => {
    event.preventDefault();
    if (!form.name.trim()) {
      setError('Policy name is required.');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      await api.createZeroTrustPolicy({
        name: form.name.trim(),
        description: form.description.trim() || undefined,
        policyType: form.policyType,
        trustScoreThreshold: Number(form.trustScoreThreshold) || 0,
        enabled: form.enabled,
      });
      await loadData();
      setShowCreate(false);
      setForm(emptyForm);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to create policy.');
    } finally {
      setSubmitting(false);
    }
  };

  const averageTrust = devices.length ? Math.round(devices.reduce((a, d) => a + d.trustScore, 0) / devices.length) : 0;
  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Zero Trust Security</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Continuous verification, device trust, and policy enforcement.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => { setError(null); setForm(emptyForm); setShowCreate(true); }}
        >
          <Plus className="h-3.5 w-3.5" /> New Policy
        </button>
      </div>

      {showCreate && (
        <FormModal
          title="New zero trust policy"
          description="Define a policy and its trust-score threshold."
          submitLabel="Create policy"
          submitting={submitting}
          error={error}
          onClose={() => setShowCreate(false)}
          onSubmit={submitCreate}
        >
          <Field label="Policy name"><TextField value={form.name} onChange={(v) => setForm((f) => ({ ...f, name: v }))} placeholder="Require MFA for admins" required /></Field>
          <Field label="Description"><TextField value={form.description} onChange={(v) => setForm((f) => ({ ...f, description: v }))} placeholder="Optional description" /></Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Policy type"><SelectField value={form.policyType} onChange={(v) => setForm((f) => ({ ...f, policyType: v as ZeroTrustPolicy['policyType'] }))} options={['device', 'user', 'network', 'application', 'data']} /></Field>
            <Field label="Trust score threshold"><TextField type="number" value={form.trustScoreThreshold} onChange={(v) => setForm((f) => ({ ...f, trustScoreThreshold: v }))} placeholder="70" /></Field>
          </div>
          <CheckboxField label="Enabled" checked={form.enabled} onChange={(c) => setForm((f) => ({ ...f, enabled: c }))} />
        </FormModal>
      )}

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total Devices', value: devices.length, icon: Shield, accent: 'text-soc-blue' },
          { label: 'Active Policies', value: policies.filter((p) => p.enabled).length, icon: Lock, accent: 'text-emerald-400' },
          { label: 'Avg Trust Score', value: averageTrust, icon: CheckCircle, accent: 'text-soc-amber' },
          { label: 'Suspended', value: devices.filter((d) => d.status === 'suspended').length, icon: AlertTriangle, accent: 'text-soc-red' }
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

      {/* Policies table + devices */}
      <div className="grid gap-4 xl:grid-cols-[1.2fr_0.8fr]">
        {/* Policies */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Active Policies</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click any policy to inspect conditions and actions</div>
            </div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('settings')}
            >Settings</button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['Policy', 'Type', 'Threshold', 'Status', ''].map((h, i) => (
                    <th key={i} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {policies.length === 0 ? (
                  <tr><td colSpan={5} className="px-4 py-6 text-sm text-soc-border-light">No policies configured yet.</td></tr>
                ) : (
                  policies.map((policy) => (
                    <tr
                      key={policy.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: policy.name, summary: 'Zero trust policy details.', detail: policy.description ?? policy.name, module: 'zero-trust' })}
                    >
                      <td className="px-4 py-2">
                        <div className="text-sm font-medium text-soc-text">{policy.name}</div>
                        <div className="text-xs text-soc-text-dim">{policy.description}</div>
                      </td>
                      <td className="px-4 py-2">
                        <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-2 py-0.5 text-[10px] font-semibold text-soc-blue">{policy.policyType}</span>
                      </td>
                      <td className="px-4 py-2 text-sm text-soc-text">{policy.trustScoreThreshold}</td>
                      <td className="px-4 py-2">
                        <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase ${policy.enabled ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400' : 'border-soc-border bg-soc-surface text-soc-border-light'}`}>
                          {policy.enabled ? 'Enabled' : 'Disabled'}
                        </span>
                      </td>
                      <td className="px-4 py-2">
                        <button
                          className="text-[11px] font-semibold text-soc-blue hover:underline"
                          onClick={(e) => { e.stopPropagation(); onOpenDrawer?.({ kind: 'approval', title: policy.name, summary: 'Edit this zero trust policy.', detail: policy.description ?? policy.name, module: 'zero-trust' }); }}
                        >Edit</button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Devices + actions */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Registered Devices</div>
            {devices.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">No registered devices yet.</div>
            ) : (
              <div className="space-y-1.5">
                {devices.map((device) => (
                  <button
                    key={device.id}
                    className="flex w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                    onClick={() => onOpenDrawer?.({ kind: 'packet', title: device.deviceName ?? device.deviceId, summary: 'Device trust details.', detail: `${device.os ?? 'Unknown OS'} · ${device.trustScore}`, module: 'zero-trust' })}
                  >
                    <div>
                      <div className="text-sm font-medium text-soc-text">{device.deviceName}</div>
                      <div className="text-xs text-soc-text-dim">{device.deviceType} · {device.os}</div>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className={`text-base font-semibold ${trustColor(device.trustScore)}`}>{device.trustScore}</span>
                      <StatusIcon status={device.status} />
                    </div>
                  </button>
                ))}
              </div>
            )}
          </div>

          <div className={`${card} p-4`}>
            <div className="mb-2 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Control Actions</div>
              <Plus className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="space-y-1.5">
              {[
                { label: 'Add policy', action: () => { setError(null); setForm(emptyForm); setShowCreate(true); } },
                { label: 'Review devices', action: () => onNavigate?.('assets') },
                { label: 'Open settings', action: () => onNavigate?.('settings') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex h-9 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={item.action}
                >
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
