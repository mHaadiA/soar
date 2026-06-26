import { useMemo } from 'react';
import { Activity, Cloud, Cpu, FileCheck, FileText, Key, Lock, Microscope, Network, Search, Settings, Shield, ShieldAlert, Target, TrendingUp, Users, Crosshair, Bell, LayoutDashboard } from 'lucide-react';
import type { ModuleId, ShellProps } from '../../types';

const modules: Array<{ id: ModuleId; name: string; icon: typeof Activity; badge?: string }> = [
  { id: 'dashboard', name: 'Mission Control', icon: LayoutDashboard },
  { id: 'alerts', name: 'Alerts', icon: Bell, badge: 'Live' },
  { id: 'incidents', name: 'Incidents', icon: ShieldAlert },
  { id: 'executive', name: 'Executive Analytics', icon: TrendingUp },
  { id: 'zero-trust', name: 'Zero Trust', icon: Lock },
  { id: 'threat-intel', name: 'Threat Intelligence', icon: Search },
  { id: 'threat-hunting', name: 'Threat Hunting', icon: Crosshair },
  { id: 'forensics', name: 'Digital Forensics', icon: Microscope },
  { id: 'assets', name: 'Assets & Endpoints', icon: Cpu },
  { id: 'honeypots', name: 'Honeypots', icon: Target, badge: '8' },
  { id: 'compliance', name: 'Compliance', icon: FileCheck },
  { id: 'integrations', name: 'Integrations', icon: Network },
  { id: 'cloud', name: 'Cloud Security', icon: Cloud },
  { id: 'users', name: 'User Management', icon: Users },
  { id: 'reports', name: 'Reports', icon: FileText },
  { id: 'licensing', name: 'Licensing', icon: Key },
  { id: 'settings', name: 'Settings', icon: Settings }
];

const CyberSOCLogo = () => (
  <svg width="32" height="32" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
    <path d="M12 2L3 7V12C3 17.55 6.84 22.74 12 24C17.16 22.74 21 17.55 21 12V7L12 2Z" fill="#58A6FF"/>
    <path d="M12 6L7 8.5V12C7 15.23 9.13 18.26 12 19.34C14.87 18.26 17 15.23 17 12V8.5L12 6Z" fill="#0B0E14"/>
    <rect x="10" y="11" width="4" height="1" fill="#58A6FF"/>
    <rect x="10" y="13" width="2" height="1" fill="#58A6FF"/>
  </svg>
);

export default function Sidebar({ activeModule, onNavigate, onOpenDrawer, currentUser, onSignOut }: ShellProps) {
  const userInitials = useMemo(() => {
    if (!currentUser) return 'SOC';
    const name = currentUser.name || currentUser.email || '';
    return name.split(/[\s@]+/).slice(0, 2).map((part: string) => part[0]?.toUpperCase() ?? '').join('') || 'SOC';
  }, [currentUser]);

  return (
    <aside className="flex w-60 shrink-0 flex-col border-r border-soc-border bg-soc-surface">
      {/* Logo */}
      <div className="flex h-14 items-center gap-3 border-b border-soc-border px-4">
        <CyberSOCLogo />
        <div>
          <div className="text-sm font-semibold leading-none text-soc-text">CyberSOC</div>
          <div className="mt-0.5 text-[11px] text-soc-border-light">Security Operations</div>
        </div>
      </div>

      {/* Nav */}
      <nav className="flex-1 overflow-y-auto py-3">
        <div className="mb-1 px-4 text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Modules</div>
        <ul className="space-y-0.5 px-2">
          {modules.map((module) => {
            const Icon = module.icon;
            const active = activeModule === module.id;
            return (
              <li key={module.id}>
                <button
                  onClick={() => onNavigate?.(module.id)}
                  className={`group flex h-9 w-full items-center gap-2.5 rounded-lg px-3 text-left text-sm transition-colors ${
                    active
                      ? 'border-l-2 border-soc-blue bg-soc-blue/10 pl-[10px] text-soc-blue'
                      : 'text-soc-text-dim hover:bg-soc-container hover:text-soc-text'
                  }`}
                >
                  <Icon className="h-[18px] w-[18px] shrink-0" />
                  <span className="flex-1 truncate font-medium">{module.name}</span>
                  {module.badge && (
                    <span className={`rounded px-1.5 py-0.5 text-[10px] font-semibold ${
                      module.badge === 'Live'
                        ? 'bg-soc-blue/15 text-soc-blue'
                        : 'bg-soc-container-high text-soc-text-dim'
                    }`}>
                      {module.badge}
                    </span>
                  )}
                </button>
              </li>
            );
          })}
        </ul>
      </nav>

      {/* Quick actions */}
      <div className="border-t border-soc-border px-2 py-2">
        <button
          className="flex h-9 w-full items-center gap-2.5 rounded-lg px-3 text-sm text-soc-text-dim transition-colors hover:bg-soc-container hover:text-soc-text"
          onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Response queue', summary: 'Review pending approvals and containment actions.' })}
        >
          <Shield className="h-[18px] w-[18px] shrink-0" />
          <span className="font-medium">Response Queue</span>
        </button>
        <button
          className="flex h-9 w-full items-center gap-2.5 rounded-lg px-3 text-sm text-soc-text-dim transition-colors hover:bg-soc-container hover:text-soc-text"
          onClick={() => onOpenDrawer?.({ kind: 'packet', title: 'Packet trace', summary: 'Inspect the latest telemetry bundle and event lineage.' })}
        >
          <Activity className="h-[18px] w-[18px] shrink-0" />
          <span className="font-medium">Packet Trace</span>
        </button>
      </div>

      {/* User */}
      <div className="border-t border-soc-border p-3">
        <div className="flex items-center gap-2.5">
          <div className="grid h-8 w-8 shrink-0 place-items-center rounded-full bg-soc-blue/20 text-xs font-semibold text-soc-blue">
            {userInitials}
          </div>
          <div className="min-w-0 flex-1">
            <div className="truncate text-xs font-medium text-soc-text">{currentUser?.name || currentUser?.email || 'SOC Analyst'}</div>
            <div className="truncate text-[10px] text-soc-border-light">{currentUser?.role || currentUser?.department || 'analyst'}</div>
          </div>
          <button
            onClick={onSignOut}
            className="shrink-0 rounded p-1 text-soc-border-light transition-colors hover:bg-soc-container hover:text-soc-text"
            title="Sign out"
          >
            <Lock className="h-3.5 w-3.5" />
          </button>
        </div>
      </div>
    </aside>
  );
}
