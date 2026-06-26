import { useState, useEffect } from 'react';
import { Key, Users, Server, Calendar, CheckCircle, ArrowRight, Sparkles } from 'lucide-react';
import { api } from '../../services/api';
import type { License, ShellProps } from '../../types';

export default function Licensing({ onOpenDrawer, onNavigate }: ShellProps) {
  const [license, setLicense] = useState<License | null>(null);

  useEffect(() => {
    void api.getLicense().then(setLicense).catch(() => setLicense(null));
  }, []);

  if (!license) {
    return (
      <div className="space-y-6">
        <div className="rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
          <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Commercial Plan</div>
          <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">License Management</h2>
          <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">No license record has been provisioned yet.</p>
        </div>
        <div className="rounded-[1.75rem] border border-dashed border-white/10 bg-white/[0.04] p-6 text-sm text-slate-400">
          Create a production license record to display entitlement, renewal, and feature coverage.
        </div>
      </div>
    );
  }

  const daysUntilExpiry = Math.floor((license.expiresAt.getTime() - Date.now()) / (1000 * 60 * 60 * 24));
  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Commercial Plan</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">License Management</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              View license capacity, entitlement, renewal status, and feature coverage.
            </p>
          </div>
          <div className="grid gap-2 sm:grid-cols-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Type</div>
              <div className="mt-1 text-lg font-semibold text-white capitalize">{license.licenseType}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Status</div>
              <div className="mt-1 text-lg font-semibold text-emerald-300 capitalize">{license.status}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Renewal</div>
              <div className="mt-1 text-lg font-semibold text-white">{daysUntilExpiry} days</div>
            </div>
          </div>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Entitlement</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Active</span>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'License Type', value: license.licenseType, icon: Key, detail: 'Open license details.' },
          { label: 'Status', value: license.status, icon: CheckCircle, detail: 'Review license state.' },
          { label: 'Users', value: `${license.usedUsers ?? 0} / ${license.maxUsers ?? 0}`, icon: Users, detail: 'Inspect user capacity.' },
          { label: 'Agents', value: `${license.usedAgents ?? 0} / ${license.maxAgents ?? 0}`, icon: Server, detail: 'Inspect agent capacity.' }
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
                  detail: license.licenseKey,
                  module: 'licensing'
                })
              }
            >
              <Icon className="mb-4 h-8 w-8 text-cyan-300" />
              <div className="text-sm text-slate-400">{stat.label}</div>
              <div className="text-2xl font-bold text-white capitalize">{stat.value}</div>
              <div className="mt-3 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-slate-400">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_0.9fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">License Details</h3>
              <p className="mt-1 text-sm text-slate-400">Entitlement, issuance, and renewal workflow.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('settings')}
            >
              Open settings
            </button>
          </div>

          <div className="space-y-4">
            <div className="flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 p-4">
              <div>
                <div className="text-sm text-slate-400">License Key</div>
                <div className="font-mono text-sm text-white">{license.licenseKey}</div>
              </div>
              <button
                className="text-cyan-300 hover:text-cyan-200 text-sm font-medium"
                onClick={() =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: 'Copy license key',
                    summary: 'License key copied to the UI packet drawer.',
                    detail: license.licenseKey,
                    module: 'licensing'
                  })
                }
              >
                Copy
              </button>
            </div>

            <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-sm text-slate-400">Issued To</div>
                <div className="mt-2 text-white">{license.issuedTo}</div>
              </div>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="text-sm text-slate-400">Renewal Date</div>
                <div className="mt-2 flex items-center gap-2 text-white">
                  <Calendar className="h-4 w-4" />
                  <span>{license.expiresAt.toLocaleDateString()}</span>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-3 md:grid-cols-2">
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Renew license', summary: 'Open the renewal workflow.', detail: 'Stage a renewal or upsell request.', module: 'licensing' })}
              >
                <div className="text-sm uppercase tracking-[0.24em] text-slate-400">Renew</div>
                <div className="mt-2 text-white">Start renewal workflow</div>
              </button>
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Upgrade entitlement', summary: 'Open the sales workflow.', detail: 'Request additional users, agents, or premium support.', module: 'licensing' })}
              >
                <div className="text-sm uppercase tracking-[0.24em] text-slate-400">Upgrade</div>
                <div className="mt-2 text-white">Request more capacity</div>
              </button>
            </div>
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Enabled Features</h3>
              <p className="mt-1 text-sm text-slate-400">Click a feature to inspect its entitlement.</p>
            </div>
            <Sparkles className="h-5 w-5 text-cyan-300" />
          </div>
          <div className="grid grid-cols-1 gap-3">
            {license.features.map((feature, idx) => (
              <button
                key={idx}
                className="flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: feature,
                    summary: 'Open enabled feature detail.',
                    detail: feature.replace(/_/g, ' '),
                    module: 'licensing'
                  })
                }
              >
                <span className="text-white capitalize">{feature.replace(/_/g, ' ')}</span>
                <ArrowRight className="h-4 w-4 text-slate-400" />
              </button>
            ))}
          </div>
        </div>
      </div>

      <div className={panel}>
        <div className="mb-5 flex items-center justify-between">
          <div>
            <h3 className="text-xl font-semibold text-white">Usage & Renewal</h3>
            <p className="mt-1 text-sm text-slate-400">Capacity trends and actions for the current entitlement.</p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Contact sales', summary: 'Open the sales approval drawer.', detail: 'Stage a contact request for renewal or expansion.', module: 'licensing' })}
          >
            Contact Sales
          </button>
        </div>
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
            <div className="flex items-center justify-between mb-2">
              <span className="text-slate-400">User Licenses</span>
                <span className="text-white">{license.usedUsers ?? 0} / {license.maxUsers ?? 0}</span>
              </div>
              <div className="h-2 w-full rounded-full bg-white/10">
              <div className="h-2 rounded-full bg-cyan-500" style={{ width: `${license.maxUsers ? Math.min(100, Math.round(((license.usedUsers ?? 0) / license.maxUsers) * 100)) : 0}%` }} />
              </div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
              <div className="flex items-center justify-between mb-2">
                <span className="text-slate-400">Agent Licenses</span>
                <span className="text-white">{license.usedAgents ?? 0} / {license.maxAgents ?? 0}</span>
              </div>
              <div className="h-2 w-full rounded-full bg-white/10">
              <div className="h-2 rounded-full bg-emerald-500" style={{ width: `${license.maxAgents ? Math.min(100, Math.round(((license.usedAgents ?? 0) / license.maxAgents) * 100)) : 0}%` }} />
              </div>
            </div>
        </div>
      </div>
    </div>
  );
}
