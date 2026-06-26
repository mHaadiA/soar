import { useEffect, useState } from 'react';
import { Bell, Database, Users, Shield, Server, Search, Layers3, FileCheck, Workflow, ChevronRight, Rocket } from 'lucide-react';
import { api } from '../../services/api';
import type { ShellProps } from '../../types';

export default function Settings({ onOpenDrawer, onNavigate }: ShellProps) {
  const [integrationCount, setIntegrationCount] = useState(0);

  useEffect(() => {
    void api.getIntegrations().then((items) => setIntegrationCount(items.length)).catch(() => setIntegrationCount(0));
  }, []);

  const quickActions = [
    { label: 'Discover assets', hint: 'Scan and onboard assets', icon: Search, action: () => onOpenDrawer?.({ kind: 'command', title: 'Discover assets', summary: 'Open the asset discovery flow.', detail: 'Stage discovery, asset import, or network scan.', module: 'assets' }) },
    { label: 'Add integration', hint: 'Connect a security tool', icon: Workflow, action: () => onOpenDrawer?.({ kind: 'approval', title: 'Add integration', summary: 'Open the integration onboarding drawer.', detail: 'Stage a new connection.', module: 'integrations' }) },
    { label: 'Add framework', hint: 'Create a compliance framework', icon: FileCheck, action: () => onOpenDrawer?.({ kind: 'approval', title: 'Add framework', summary: 'Open the compliance framework drawer.', module: 'compliance' }) },
    { label: 'Invite user', hint: 'Add operators and reviewers', icon: Users, action: () => onOpenDrawer?.({ kind: 'approval', title: 'Invite user', summary: 'Open the user invitation drawer.', module: 'users' }) },
    { label: 'Retain data', hint: 'Adjust retention policies', icon: Database, action: () => onOpenDrawer?.({ kind: 'packet', title: 'Retention controls', summary: 'Open data retention settings.' }) },
    { label: 'Open reports', hint: 'Jump to report generation', icon: Layers3, action: () => onNavigate?.('reports') }
  ];

  const roadmapItems = [
    { title: 'Agent-based discovery', status: 'planned', detail: 'Host enrollment and credentialed inventory sync for deeper asset context.', action: () => onNavigate?.('assets') },
    { title: 'Incident SLAs', status: 'in progress', detail: 'Due dates, escalation ladders, and breach reminders in the incident console.', action: () => onNavigate?.('incidents') },
    { title: 'Executive exports', status: 'planned', detail: 'Board-ready PDF and wallboard snapshots for leadership reviews.', action: () => onNavigate?.('reports') }
  ];

  const card = 'rounded-lg border border-soc-border bg-soc-container';
  const row = 'flex items-center justify-between rounded-lg border border-soc-border bg-soc-surface p-3 transition hover:border-soc-blue/40 hover:bg-soc-blue/5';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Settings</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Configure system settings, integrations, discovery, and governance.</p>
        </div>
        <div className="flex items-center gap-2">
          {[
            { label: 'System', value: 'Healthy', color: 'text-emerald-400' },
            { label: 'Integrations', value: `${integrationCount} linked`, color: 'text-soc-blue' }
          ].map((s) => (
            <div key={s.label} className="rounded-lg border border-soc-border bg-soc-surface px-3 py-1.5">
              <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{s.label}</div>
              <div className={`text-xs font-semibold ${s.color}`}>{s.value}</div>
            </div>
          ))}
        </div>
      </div>

      {/* Quick actions */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {quickActions.map((item) => {
          const Icon = item.icon;
          return (
            <button key={item.label} className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`} onClick={item.action}>
              <div className="flex items-start justify-between gap-3">
                <div>
                  <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Quick Action</div>
                  <div className="mt-1.5 text-sm font-semibold text-soc-text">{item.label}</div>
                  <div className="mt-0.5 text-xs text-soc-text-dim">{item.hint}</div>
                </div>
                <div className="rounded-lg border border-soc-border bg-soc-surface p-2">
                  <Icon className="h-4 w-4 text-soc-blue" />
                </div>
              </div>
            </button>
          );
        })}
      </div>

      {/* System config + notifications */}
      <div className="grid gap-4 xl:grid-cols-2">
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center gap-2">
            <Server className="h-4 w-4 text-soc-blue" />
            <div className="text-sm font-semibold text-soc-text">System Configuration</div>
          </div>
          <div className="space-y-2">
            {[
              { label: 'System Name', value: 'CyberSOC Platform', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Edit system name', summary: 'Open the system configuration drawer.' }) },
              { label: 'Timezone', value: 'UTC-5 (EST)', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Edit timezone', summary: 'Open the timezone configuration drawer.' }) },
              { label: 'Session Timeout', value: '30 minutes', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Edit session timeout', summary: 'Open the session timeout drawer.' }) }
            ].map((item) => (
              <div key={item.label} className={row}>
                <div>
                  <div className="text-sm font-medium text-soc-text">{item.label}</div>
                  <div className="text-xs text-soc-text-dim">{item.value}</div>
                </div>
                <button className="text-[11px] font-semibold text-soc-blue hover:underline" onClick={item.action}>Edit</button>
              </div>
            ))}
          </div>
        </div>

        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center gap-2">
            <Bell className="h-4 w-4 text-soc-amber" />
            <div className="text-sm font-semibold text-soc-text">Notifications</div>
          </div>
          <div className="space-y-2">
            {[
              { label: 'Email Alerts', desc: 'Receive critical alerts via email', defaultOn: true },
              { label: 'Slack Integration', desc: 'Send alerts to Slack channel', defaultOn: true },
              { label: 'SMS Alerts', desc: 'Critical incidents only', defaultOn: false }
            ].map((item) => (
              <div key={item.label} className={row}>
                <div>
                  <div className="text-sm font-medium text-soc-text">{item.label}</div>
                  <div className="text-xs text-soc-text-dim">{item.desc}</div>
                </div>
                <label className="relative inline-flex cursor-pointer items-center">
                  <input type="checkbox" className="sr-only peer" defaultChecked={item.defaultOn} />
                  <div className="peer h-5 w-9 rounded-full bg-soc-border after:absolute after:left-[2px] after:top-[2px] after:h-4 after:w-4 after:rounded-full after:bg-white after:transition-all peer-checked:bg-soc-blue peer-checked:after:translate-x-4" />
                </label>
              </div>
            ))}
          </div>
        </div>

        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center gap-2">
            <Shield className="h-4 w-4 text-emerald-400" />
            <div className="text-sm font-semibold text-soc-text">Security Settings</div>
          </div>
          <div className="space-y-2">
            {[
              { label: 'Two-Factor Auth', desc: 'Require 2FA for all users', toggle: true, defaultOn: true, action: undefined },
              { label: 'Password Policy', desc: 'Min 12 chars, complexity required', toggle: false, defaultOn: true, action: () => onOpenDrawer?.({ kind: 'approval', title: 'Password policy', summary: 'Open password policy configuration.' }) },
              { label: 'IP Whitelist', desc: '5 addresses configured', toggle: false, defaultOn: true, action: () => onOpenDrawer?.({ kind: 'approval', title: 'IP whitelist', summary: 'Open IP whitelist management.' }) }
            ].map((item) => (
              <div key={item.label} className={row}>
                <div>
                  <div className="text-sm font-medium text-soc-text">{item.label}</div>
                  <div className="text-xs text-soc-text-dim">{item.desc}</div>
                </div>
                {item.toggle ? (
                  <label className="relative inline-flex cursor-pointer items-center">
                    <input type="checkbox" className="sr-only peer" defaultChecked={item.defaultOn} />
                    <div className="peer h-5 w-9 rounded-full bg-soc-border after:absolute after:left-[2px] after:top-[2px] after:h-4 after:w-4 after:rounded-full after:bg-white after:transition-all peer-checked:bg-soc-blue peer-checked:after:translate-x-4" />
                  </label>
                ) : (
                  <button className="text-[11px] font-semibold text-soc-blue hover:underline" onClick={item.action}>Configure</button>
                )}
              </div>
            ))}
          </div>
        </div>

        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center gap-2">
            <Database className="h-4 w-4 text-soc-amber" />
            <div className="text-sm font-semibold text-soc-text">Data Retention</div>
          </div>
          <div className="space-y-2">
            {[
              { label: 'Security Events', desc: '365 days', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Security events retention', summary: 'Open data retention controls.' }) },
              { label: 'Audit Logs', desc: '730 days', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Audit log retention', summary: 'Open audit retention controls.' }) },
              { label: 'Reports', desc: '90 days', action: () => onOpenDrawer?.({ kind: 'packet', title: 'Report retention', summary: 'Open report retention controls.' }) }
            ].map((item) => (
              <div key={item.label} className={row}>
                <div>
                  <div className="text-sm font-medium text-soc-text">{item.label}</div>
                  <div className="text-xs text-soc-text-dim">Retain for {item.desc}</div>
                </div>
                <button className="text-[11px] font-semibold text-soc-blue hover:underline" onClick={item.action}>Edit</button>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Roadmap */}
      <div className={`${card} p-4`}>
        <div className="mb-3 flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Rocket className="h-4 w-4 text-violet-400" />
            <div className="text-sm font-semibold text-soc-text">Roadmap</div>
          </div>
          <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('dashboard')}>Command center</button>
        </div>
        <div className="grid gap-3 lg:grid-cols-3">
          {roadmapItems.map((item) => (
            <button key={item.title} className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={item.action}>
              <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${item.status === 'in progress' ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber' : 'border-violet-400/30 bg-violet-400/10 text-violet-400'}`}>{item.status}</span>
              <div className="mt-2 text-sm font-semibold text-soc-text">{item.title}</div>
              <div className="mt-0.5 text-xs leading-5 text-soc-text-dim">{item.detail}</div>
            </button>
          ))}
        </div>
      </div>

      {/* Integration shortcuts + module shortcuts */}
      <div className="grid gap-4 xl:grid-cols-2">
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div className="flex items-center gap-2">
              <Search className="h-4 w-4 text-soc-blue" />
              <div className="text-sm font-semibold text-soc-text">Discovery & Onboarding</div>
            </div>
            <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('assets')}>Assets</button>
          </div>
          <div className="space-y-1.5">
            {[
              { label: 'Discover assets', detail: 'Scan the network and onboard discovered hosts.', action: () => onNavigate?.('assets') },
              { label: 'Add framework', detail: 'Create compliance frameworks and control sets.', action: () => onNavigate?.('compliance') },
              { label: 'Invite users', detail: 'Stage onboarding and access requests.', action: () => onNavigate?.('users') }
            ].map((item) => (
              <button key={item.label} className="flex h-10 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={item.action}>
                <div>
                  <div className="text-xs font-medium text-soc-text">{item.label}</div>
                  <div className="text-[10px] text-soc-text-dim">{item.detail}</div>
                </div>
                <ChevronRight className="h-4 w-4 text-soc-border-light" />
              </button>
            ))}
          </div>
        </div>

        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div className="flex items-center gap-2">
              <Layers3 className="h-4 w-4 text-soc-blue" />
              <div className="text-sm font-semibold text-soc-text">Module Shortcuts</div>
            </div>
            <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('integrations')}>Integrations</button>
          </div>
          <div className="grid gap-1.5 sm:grid-cols-2">
            {[
              { label: 'Assets', target: 'assets' as const },
              { label: 'Compliance', target: 'compliance' as const },
              { label: 'Integrations', target: 'integrations' as const },
              { label: 'Reports', target: 'reports' as const },
              { label: 'Users', target: 'users' as const },
              { label: 'Threat Intel', target: 'threat-intel' as const }
            ].map((item) => (
              <button key={item.label} className="flex h-9 items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={() => onNavigate?.(item.target)}>
                <span className="text-xs font-medium text-soc-text">{item.label}</span>
                <ChevronRight className="h-3.5 w-3.5 text-soc-border-light" />
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
