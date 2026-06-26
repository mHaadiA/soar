import { Shield, Lock, CheckCircle, XCircle, AlertTriangle, Plus, ArrowRight, Sparkles } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { ZeroTrustPolicy, ZeroTrustDevice, ShellProps } from '../../types';

export default function ZeroTrust({ onOpenDrawer, onNavigate }: ShellProps) {
  const [policies, setPolicies] = useState<ZeroTrustPolicy[]>([]);
  const [devices, setDevices] = useState<ZeroTrustDevice[]>([]);

  useEffect(() => {
    void api.getZeroTrust()
      .then(({ policies: loadedPolicies, devices: loadedDevices }) => {
        setPolicies(loadedPolicies);
        setDevices(loadedDevices);
      })
      .catch(() => {
        setPolicies([]);
        setDevices([]);
      });
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  const getTrustScoreColor = (score: number) => (score >= 90 ? 'text-emerald-300' : score >= 70 ? 'text-amber-300' : 'text-rose-300');
  const averageTrust = devices.length ? Math.round(devices.reduce((acc, d) => acc + d.trustScore, 0) / devices.length) : 0;

  const getStatusIcon = (status?: string) => {
    switch (status) {
      case 'active':
        return <CheckCircle className="h-5 w-5 text-emerald-300" />;
      case 'suspended':
        return <AlertTriangle className="h-5 w-5 text-amber-300" />;
      case 'revoked':
        return <XCircle className="h-5 w-5 text-rose-300" />;
      default:
        return null;
    }
  };

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Trust Fabric</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Zero Trust Security</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Continuous verification, device trust, and policy enforcement with direct links to the control plane.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Create zero trust policy',
                summary: 'Open the policy authoring flow for a new device, user, network, or data policy.',
                detail: 'This opens a truthful UI drawer for policy work.',
                module: 'zero-trust'
              })
            }
          >
            New Policy
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Continuous verification</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total Devices', value: devices.length, icon: Shield, detail: 'Open registered devices.' },
          { label: 'Active Policies', value: policies.filter((p) => p.enabled).length, icon: Lock, detail: 'Review policy coverage.' },
          { label: 'Avg Trust Score', value: averageTrust, icon: CheckCircle, detail: 'Inspect trust posture.' },
          { label: 'Suspended', value: devices.filter((d) => d.status === 'suspended').length, icon: AlertTriangle, detail: 'Review blocked devices.' }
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
                  detail: 'Open zero trust posture details.',
                  module: 'zero-trust'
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

      <div className="grid gap-6 xl:grid-cols-[1.2fr_0.8fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Active Policies</h3>
              <p className="mt-1 text-sm text-slate-400">Click any policy to inspect conditions and actions.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('settings')}
            >
              Open settings
            </button>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Policy</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Type</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Trust Threshold</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {policies.length ? policies.map((policy) => (
                  <tr key={policy.id} className="cursor-pointer hover:bg-white/5" onClick={() => onOpenDrawer?.({ kind: 'packet', title: policy.name, summary: 'Open zero trust policy details.', detail: policy.description ?? policy.name, module: 'zero-trust' })}>
                    <td className="px-4 py-4">
                      <div className="text-white font-medium">{policy.name}</div>
                      <div className="text-sm text-slate-400">{policy.description}</div>
                    </td>
                    <td className="px-4 py-4">
                      <span className="rounded-full bg-cyan-400/10 px-3 py-1 text-xs font-medium text-cyan-200">{policy.policyType}</span>
                    </td>
                    <td className="px-4 py-4 text-sm text-white">{policy.trustScoreThreshold}</td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${policy.enabled ? 'bg-emerald-500/10 text-emerald-300' : 'bg-slate-500/10 text-slate-300'}`}>
                        {policy.enabled ? 'Enabled' : 'Disabled'}
                      </span>
                    </td>
                    <td className="px-4 py-4">
                      <button
                        className="text-sm font-medium text-cyan-300 hover:text-cyan-200"
                        onClick={(event) => {
                          event.stopPropagation();
                          onOpenDrawer?.({ kind: 'approval', title: policy.name, summary: 'Open the zero trust policy editor.', detail: policy.description ?? policy.name, module: 'zero-trust' });
                        }}
                      >
                        Edit
                      </button>
                    </td>
                  </tr>
                )) : (
                  <tr>
                    <td colSpan={5} className="px-4 py-6 text-sm text-slate-400">No policies configured yet.</td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Registered Devices</h3>
                <p className="mt-1 text-sm text-slate-400">Device trust posture and verification state.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {devices.length ? devices.map((device) => (
                <button
                  key={device.id}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                    onClick={() => onOpenDrawer?.({ kind: 'packet', title: device.deviceName ?? device.deviceId, summary: 'Open device trust details.', detail: `${device.os ?? 'Unknown OS'} • ${device.trustScore}`, module: 'zero-trust' })}
                >
                  <div>
                    <div className="font-medium text-white">{device.deviceName}</div>
                    <div className="mt-1 text-sm text-slate-400">{device.deviceType} • {device.os}</div>
                  </div>
                  <div className="flex items-center gap-3">
                    <span className={`text-lg font-semibold ${getTrustScoreColor(device.trustScore)}`}>{device.trustScore}</span>
                    {getStatusIcon(device.status)}
                  </div>
                </button>
                )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No registered devices yet.</div>}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Control Actions</h3>
                <p className="mt-1 text-sm text-slate-400">Common zero trust next steps.</p>
              </div>
              <Plus className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Add policy', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Create zero trust policy', summary: 'Open the policy authoring flow.', module: 'zero-trust' }) },
                { label: 'Review devices', action: () => onNavigate?.('assets') },
                { label: 'Open settings', action: () => onNavigate?.('settings') }
              ].map((item) => (
                <button key={item.label} className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={item.action}>
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">Open module</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
