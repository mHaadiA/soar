import { useEffect, useState } from 'react';
import { Bell, Database, Users, Shield, Server, Search, Layers3, FileCheck, Workflow, ArrowRight, Rocket } from 'lucide-react';
import { api } from '../../services/api';
import type { ShellProps } from '../../types';
import ChangePasswordCard from './soc/ChangePasswordCard';

export default function Settings({ onOpenDrawer, onNavigate }: ShellProps) {
  const [integrationCount, setIntegrationCount] = useState(0);
  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';
  const row = 'flex items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 p-4 transition hover:border-cyan-400/30 hover:bg-cyan-400/10';

  useEffect(() => {
    void api.getIntegrations().then((items) => setIntegrationCount(items.length)).catch(() => setIntegrationCount(0));
  }, []);

  const quickActions = [
    {
      label: 'Discover assets',
      hint: 'Scan and onboard assets into inventory',
      icon: Search,
      action: () =>
        onOpenDrawer?.({
          kind: 'command',
          title: 'Discover assets',
          summary: 'Open the asset discovery flow.',
          detail: 'Use this to stage discovery, asset import, or network scan actions.',
          module: 'assets'
        })
    },
    {
      label: 'Add integration',
      hint: 'Connect a new security tool',
      icon: Workflow,
      action: () =>
        onOpenDrawer?.({
          kind: 'approval',
          title: 'Add integration',
          summary: 'Open the integration onboarding drawer.',
          detail: 'Stage a new connection to Wazuh, MISP, TheHive, Cortex, or a custom tool.',
          module: 'integrations'
        })
    },
    {
      label: 'Add framework',
      hint: 'Create a compliance framework',
      icon: FileCheck,
      action: () =>
        onOpenDrawer?.({
          kind: 'approval',
          title: 'Add framework',
          summary: 'Open the compliance framework drawer.',
          detail: 'Stage a new compliance framework or control set for governance tracking.',
          module: 'compliance'
        })
    },
    {
      label: 'Invite user',
      hint: 'Add operators and reviewers',
      icon: Users,
      action: () =>
        onOpenDrawer?.({
          kind: 'approval',
          title: 'Invite user',
          summary: 'Open the user invitation drawer.',
          detail: 'Create a user invite, role assignment, and onboarding checklist.',
          module: 'users'
        })
    },
    {
      label: 'Retain data',
      hint: 'Adjust logs and reports retention',
      icon: Database,
      action: () =>
        onOpenDrawer?.({
          kind: 'packet',
          title: 'Retention controls',
          summary: 'Open data retention settings.',
          detail: 'Adjust security event, audit log, and report retention policies.'
        })
    },
    {
      label: 'Open reports',
      hint: 'Jump to report generation',
      icon: Layers3,
      action: () => onNavigate?.('reports')
    }
  ];

  const roadmapItems = [
    {
      title: 'Agent-based discovery',
      status: 'planned',
      detail: 'Add host enrollment and credentialed inventory sync for deeper asset context.',
      action: () => onNavigate?.('assets')
    },
    {
      title: 'Incident SLAs',
      status: 'in progress',
      detail: 'Expand due dates, escalation ladders, and breach reminders in the incident console.',
      action: () => onNavigate?.('incidents')
    },
    {
      title: 'Executive exports',
      status: 'planned',
      detail: 'Add board-ready PDF and wallboard snapshots for leadership reviews.',
      action: () => onNavigate?.('reports')
    }
  ];

  return (
    <div className="space-y-6">
      <ChangePasswordCard />

      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Control Plane</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Settings</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Configure system settings, integrations, discovery, governance, and onboarding flows from one place.
            </p>
          </div>
          <div className="grid gap-2 sm:grid-cols-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-left">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">System</div>
              <div className="mt-1 text-lg font-semibold text-white">Healthy</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-left">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Policies</div>
              <div className="mt-1 text-lg font-semibold text-white">Active</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-left">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Integrations</div>
              <div className="mt-1 text-lg font-semibold text-white">{integrationCount} linked</div>
            </div>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        {quickActions.map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.label}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={item.action}
            >
              <div className="flex items-start justify-between gap-4">
                <div>
                  <div className="text-xs uppercase tracking-[0.24em] text-slate-400">Quick Action</div>
                  <div className="mt-2 text-lg font-semibold text-white">{item.label}</div>
                  <p className="mt-2 text-sm leading-6 text-slate-400">{item.hint}</p>
                </div>
                <div className="rounded-2xl border border-white/10 bg-white/5 p-3">
                  <Icon className="h-5 w-5 text-cyan-300" />
                </div>
              </div>
              <div className="mt-4 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-cyan-200">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <div className={panel}>
          <div className="mb-5 flex items-center space-x-3">
            <Server className="h-6 w-6 text-cyan-300" />
            <h3 className="text-xl font-semibold text-white">System Configuration</h3>
          </div>
          <div className="space-y-4">
            <div className={row}>
              <div>
                <div className="text-white font-medium">System Name</div>
                <div className="text-sm text-slate-400">CyberSOC Platform</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Edit system name', summary: 'Open the system configuration drawer.' })}>Edit</button>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Timezone</div>
                <div className="text-sm text-slate-400">UTC-5 (EST)</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Edit timezone', summary: 'Open the timezone configuration drawer.' })}>Edit</button>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Session Timeout</div>
                <div className="text-sm text-slate-400">30 minutes</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Edit session timeout', summary: 'Open the session timeout drawer.' })}>Edit</button>
            </div>
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center space-x-3">
            <Bell className="h-6 w-6 text-cyan-300" />
            <h3 className="text-xl font-semibold text-white">Notifications</h3>
          </div>
          <div className="space-y-4">
            <div className={row}>
              <div>
                <div className="text-white font-medium">Email Alerts</div>
                <div className="text-sm text-slate-400">Receive critical alerts via email</div>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input type="checkbox" className="sr-only peer" defaultChecked />
                <div className="peer h-6 w-11 rounded-full bg-slate-700 after:absolute after:left-[2px] after:top-[2px] after:h-5 after:w-5 after:rounded-full after:border after:border-slate-300 after:bg-white after:transition-all after:content-[''] peer-checked:bg-cyan-500 peer-checked:after:translate-x-full"></div>
              </label>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Slack Integration</div>
                <div className="text-sm text-slate-400">Send alerts to Slack channel</div>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input type="checkbox" className="sr-only peer" defaultChecked />
                <div className="peer h-6 w-11 rounded-full bg-slate-700 after:absolute after:left-[2px] after:top-[2px] after:h-5 after:w-5 after:rounded-full after:border after:border-slate-300 after:bg-white after:transition-all after:content-[''] peer-checked:bg-cyan-500 peer-checked:after:translate-x-full"></div>
              </label>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">SMS Alerts</div>
                <div className="text-sm text-slate-400">Critical incidents only</div>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input type="checkbox" className="sr-only peer" />
                <div className="peer h-6 w-11 rounded-full bg-slate-700 after:absolute after:left-[2px] after:top-[2px] after:h-5 after:w-5 after:rounded-full after:border after:border-slate-300 after:bg-white after:transition-all after:content-[''] peer-checked:bg-cyan-500 peer-checked:after:translate-x-full"></div>
              </label>
            </div>
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center space-x-3">
            <Shield className="h-6 w-6 text-emerald-300" />
            <h3 className="text-xl font-semibold text-white">Security Settings</h3>
          </div>
          <div className="space-y-4">
            <div className={row}>
              <div>
                <div className="text-white font-medium">Two-Factor Authentication</div>
                <div className="text-sm text-slate-400">Require 2FA for all users</div>
              </div>
              <label className="relative inline-flex items-center cursor-pointer">
                <input type="checkbox" className="sr-only peer" defaultChecked />
                <div className="peer h-6 w-11 rounded-full bg-slate-700 after:absolute after:left-[2px] after:top-[2px] after:h-5 after:w-5 after:rounded-full after:border after:border-slate-300 after:bg-white after:transition-all after:content-[''] peer-checked:bg-cyan-500 peer-checked:after:translate-x-full"></div>
              </label>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Password Policy</div>
                <div className="text-sm text-slate-400">Minimum 12 characters, complexity required</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Password policy', summary: 'Open password policy configuration.' })}>Configure</button>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">IP Whitelist</div>
                <div className="text-sm text-slate-400">5 addresses configured</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'IP whitelist', summary: 'Open IP whitelist management.' })}>Manage</button>
            </div>
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center space-x-3">
            <Database className="h-6 w-6 text-amber-300" />
            <h3 className="text-xl font-semibold text-white">Data Retention</h3>
          </div>
          <div className="space-y-4">
            <div className={row}>
              <div>
                <div className="text-white font-medium">Security Events</div>
                <div className="text-sm text-slate-400">Retain for 24 hours</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Security events retention', summary: 'Open data retention controls.' })}>Edit</button>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Audit Logs</div>
                <div className="text-sm text-slate-400">Retain for 24 hours</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Audit log retention', summary: 'Open audit retention controls.' })}>Edit</button>
            </div>
            <div className={row}>
              <div>
                <div className="text-white font-medium">Reports</div>
                <div className="text-sm text-slate-400">Retain for 24 hours</div>
              </div>
              <button className="text-cyan-300 hover:text-cyan-200 text-sm font-medium" onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Report retention', summary: 'Open report retention controls.' })}>Edit</button>
            </div>
          </div>
        </div>
      </div>

      <div className={panel}>
        <div className="mb-5 flex items-center justify-between gap-4">
          <div className="flex items-center space-x-3">
            <Rocket className="h-6 w-6 text-fuchsia-300" />
            <div>
              <h3 className="text-xl font-semibold text-white">Roadmap</h3>
              <p className="text-sm text-slate-400">Forward-looking work that stays tied to real modules and operator workflows.</p>
            </div>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onNavigate?.('dashboard')}
          >
            Open command center
          </button>
        </div>

        <div className="grid gap-4 lg:grid-cols-3">
          {roadmapItems.map((item) => {
            const tone =
              item.status === 'in progress'
                ? 'border-amber-400/20 bg-amber-400/10 text-amber-200'
                : 'border-fuchsia-400/20 bg-fuchsia-400/10 text-fuchsia-200';

            return (
              <button
                key={item.title}
                className="rounded-[1.5rem] border border-white/10 bg-slate-950/40 p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={item.action}
              >
                <div className="flex items-start justify-between gap-4">
                  <div>
                    <div className={`inline-flex rounded-full border px-3 py-1 text-[11px] uppercase tracking-[0.18em] ${tone}`}>{item.status}</div>
                    <div className="mt-3 text-lg font-semibold text-white">{item.title}</div>
                    <p className="mt-2 text-sm leading-6 text-slate-400">{item.detail}</p>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </div>
                <div className="mt-4 text-xs uppercase tracking-[0.22em] text-cyan-200">Open related module</div>
              </button>
            );
          })}
        </div>
      </div>

      <div className={panel}>
        <div className="mb-5 flex items-center justify-between">
          <div className="flex items-center space-x-3">
            <Users className="h-6 w-6 text-violet-300" />
            <h3 className="text-xl font-semibold text-white">Integration Settings</h3>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Add integration', summary: 'Open integration onboarding drawer.', module: 'integrations' })}
          >
            Add Integration
          </button>
        </div>
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          {[
            { name: 'Wazuh', status: 'Connected', color: 'green' },
            { name: 'MISP', status: 'Connected', color: 'green' },
            { name: 'TheHive', status: 'Disconnected', color: 'red' }
          ].map((integration, idx) => (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Configure integration', summary: 'Open integration configuration drawer.', detail: integration.name })}
            >
              <div className="flex items-center justify-between mb-2">
                <h4 className="text-white font-medium">{integration.name}</h4>
                <span className={`rounded-full px-2 py-1 text-xs font-medium ${
                  integration.color === 'green' ? 'bg-emerald-900 text-emerald-300' : 'bg-rose-900 text-rose-300'
                }`}>
                  {integration.status}
                </span>
              </div>
              <div className="mt-4 flex items-center justify-between text-xs uppercase tracking-[0.2em] text-slate-400">
                Configure
                <span className="inline-flex items-center gap-1">
                  Open
                  <span className="text-cyan-300">•</span>
                </span>
              </div>
            </button>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div className="flex items-center space-x-3">
              <Search className="h-6 w-6 text-cyan-300" />
              <h3 className="text-xl font-semibold text-white">Discovery & Onboarding</h3>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('assets')}>
              Open assets
            </button>
          </div>
          <div className="space-y-3">
            {[
              { label: 'Discover assets', detail: 'Scan the network and onboard discovered hosts.', action: () => onNavigate?.('assets') },
              { label: 'Add framework', detail: 'Create compliance frameworks and control sets.', action: () => onNavigate?.('compliance') },
              { label: 'Invite users', detail: 'Stage onboarding and access requests.', action: () => onNavigate?.('users') }
            ].map((item) => (
              <button
                key={item.label}
                className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={item.action}
              >
                <div>
                  <div className="font-medium text-white">{item.label}</div>
                  <div className="mt-1 text-sm text-slate-400">{item.detail}</div>
                </div>
                <ArrowRight className="h-4 w-4 text-slate-400" />
              </button>
            ))}
          </div>
        </div>

        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div className="flex items-center space-x-3">
              <Layers3 className="h-6 w-6 text-cyan-300" />
              <h3 className="text-xl font-semibold text-white">Module Shortcuts</h3>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('integrations')}>
              Open integrations
            </button>
          </div>
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            {[
              { label: 'Assets', target: 'assets' as const },
              { label: 'Compliance', target: 'compliance' as const },
              { label: 'Integrations', target: 'integrations' as const },
              { label: 'Reports', target: 'reports' as const },
              { label: 'Users', target: 'users' as const },
              { label: 'Threat Intel', target: 'threat-intel' as const }
            ].map((item) => (
              <button
                key={item.label}
                className="rounded-2xl border border-white/10 bg-white/[0.04] px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onNavigate?.(item.target)}
              >
                <div className="text-sm uppercase tracking-[0.22em] text-slate-400">{item.label}</div>
                <div className="mt-2 text-white">Open module</div>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}