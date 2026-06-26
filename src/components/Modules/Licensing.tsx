import { useState, useEffect } from 'react';
import { Key, Users, Server, Calendar, CheckCircle, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import type { License, ShellProps } from '../../types';

export default function Licensing({ onOpenDrawer, onNavigate }: ShellProps) {
  const [license, setLicense] = useState<License | null>(null);

  useEffect(() => {
    void api.getLicense().then(setLicense).catch(() => setLicense(null));
  }, []);

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  if (!license) {
    return (
      <div className="space-y-4">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">License Management</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">No license record has been provisioned yet.</p>
        </div>
        <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-8 text-center text-sm text-soc-border-light">
          Create a production license record to display entitlement, renewal, and feature coverage.
        </div>
      </div>
    );
  }

  const daysUntilExpiry = Math.floor((license.expiresAt.getTime() - Date.now()) / (1000 * 60 * 60 * 24));
  const expiryColor = daysUntilExpiry < 30 ? 'text-soc-red' : daysUntilExpiry < 90 ? 'text-soc-amber' : 'text-emerald-400';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">License Management</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Entitlement, capacity, renewal status, and feature coverage.</p>
        </div>
        <div className="flex items-center gap-2">
          <span className="rounded border border-emerald-400/30 bg-emerald-400/10 px-2 py-0.5 text-[10px] font-semibold uppercase text-emerald-400">{license.status}</span>
          <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold uppercase text-soc-text-dim capitalize">{license.licenseType}</span>
        </div>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'License Type', value: license.licenseType, icon: Key, accent: 'text-soc-blue' },
          { label: 'Status', value: license.status, icon: CheckCircle, accent: 'text-emerald-400' },
          { label: 'Users', value: `${license.usedUsers ?? 0} / ${license.maxUsers ?? 0}`, icon: Users, accent: 'text-soc-amber' },
          { label: 'Agents', value: `${license.usedAgents ?? 0} / ${license.maxAgents ?? 0}`, icon: Server, accent: 'text-soc-red' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <div key={stat.label} className={`${card} p-4`}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-xl font-semibold capitalize text-soc-text">{stat.value}</div>
            </div>
          );
        })}
      </div>

      {/* License details + features */}
      <div className="grid gap-4 xl:grid-cols-[1.1fr_0.9fr]">
        {/* License details */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div className="text-sm font-semibold text-soc-text">License Details</div>
            <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('settings')}>Settings</button>
          </div>
          <div className="space-y-3">
            <div className="flex items-center justify-between rounded-lg border border-soc-border bg-soc-surface p-3">
              <div>
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">License Key</div>
                <div className="mt-1 font-soc-mono text-xs text-soc-text">{license.licenseKey}</div>
              </div>
              <button
                className="text-[11px] font-semibold text-soc-blue hover:underline"
                onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'License key', summary: 'License key detail.', detail: license.licenseKey, module: 'licensing' })}
              >Copy</button>
            </div>
            <div className="grid gap-2 sm:grid-cols-2">
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Issued To</div>
                <div className="mt-1 text-sm text-soc-text">{license.issuedTo}</div>
              </div>
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Renewal Date</div>
                <div className="mt-1 flex items-center gap-1.5">
                  <Calendar className="h-3.5 w-3.5 text-soc-text-dim" />
                  <span className={`text-sm font-semibold ${expiryColor}`}>{license.expiresAt.toLocaleDateString()} ({daysUntilExpiry}d)</span>
                </div>
              </div>
            </div>
            <div className="grid gap-2 sm:grid-cols-2">
              <button className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Renew license', summary: 'Open the renewal workflow.', detail: 'Stage a renewal or upsell request.', module: 'licensing' })}>
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Renew</div>
                <div className="mt-1 text-sm font-medium text-soc-text">Start renewal workflow</div>
              </button>
              <button className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Upgrade entitlement', summary: 'Open the sales workflow.', detail: 'Request additional users, agents, or premium support.', module: 'licensing' })}>
                <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Upgrade</div>
                <div className="mt-1 text-sm font-medium text-soc-text">Request more capacity</div>
              </button>
            </div>
            {/* Usage bars */}
            <div className="space-y-3">
              {[
                { label: 'User Licenses', used: license.usedUsers ?? 0, max: license.maxUsers ?? 0, color: 'bg-soc-blue' },
                { label: 'Agent Licenses', used: license.usedAgents ?? 0, max: license.maxAgents ?? 0, color: 'bg-emerald-400' }
              ].map((usage) => (
                <div key={usage.label} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                  <div className="mb-2 flex items-center justify-between">
                    <span className="text-xs text-soc-text-dim">{usage.label}</span>
                    <span className="font-soc-mono text-xs font-semibold text-soc-text">{usage.used} / {usage.max}</span>
                  </div>
                  <div className="h-1.5 w-full overflow-hidden rounded-full bg-soc-border/40">
                    <div className={`h-full rounded-full ${usage.color}`} style={{ width: `${usage.max ? Math.min(100, Math.round((usage.used / usage.max) * 100)) : 0}%` }} />
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* Features + contact */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 text-sm font-semibold text-soc-text">Enabled Features</div>
            {license.features.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">No features listed.</div>
            ) : (
              <div className="space-y-1.5">
                {license.features.map((feature, i) => (
                  <button
                    key={i}
                    className="flex h-9 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                    onClick={() => onOpenDrawer?.({ kind: 'packet', title: feature, summary: 'Enabled feature detail.', detail: feature.replace(/_/g, ' '), module: 'licensing' })}
                  >
                    <span className="text-sm capitalize text-soc-text">{feature.replace(/_/g, ' ')}</span>
                    <ChevronRight className="h-4 w-4 text-soc-border-light" />
                  </button>
                ))}
              </div>
            )}
          </div>
          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Sales & Renewal</div>
            <button
              className="flex h-9 w-full items-center justify-center gap-1.5 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90"
              onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Contact sales', summary: 'Open the sales approval drawer.', detail: 'Stage a contact request for renewal or expansion.', module: 'licensing' })}
            >Contact Sales</button>
          </div>
        </div>
      </div>
    </div>
  );
}
