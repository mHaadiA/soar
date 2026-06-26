import { useMemo } from 'react';
import {
  Activity,
  ArrowRight,
  Bell,
  Cloud,
  Cpu,
  FileCheck,
  FileText,
  Key,
  Lock,
  Microscope,
  Network,
  Search,
  Server,
  Settings,
  Shield,
  ShieldAlert,
  Sparkles,
  Target,
  TrendingUp,
  Crosshair,
  Map,
  Zap,
  ShieldCheck,
  Users,
  Terminal,
  BarChart3,
  Globe
} from 'lucide-react';
import type { LucideIcon } from 'lucide-react';
import type { ModuleId, ShellProps } from '../../types';

interface ModuleDef {
  id: ModuleId;
  name: string;
  icon: LucideIcon;
  badge?: string;
}

interface GroupDef {
  label: string;
  modules: ModuleDef[];
}

const groups: GroupDef[] = [
  {
    label: 'Mission',
    modules: [
      { id: 'mission-control', name: 'Mission Control', icon: Activity },
      { id: 'command-dashboard', name: 'Command Dashboard', icon: Zap },
      { id: 'soc-performance', name: 'SOC Performance', icon: BarChart3 },
      { id: 'digital-twin', name: 'Digital Twin', icon: Globe, badge: 'New' },
      { id: 'global-attack-map', name: 'Global Attack Map', icon: Map, badge: 'Live' }
    ]
  },
  {
    label: 'Triage',
    modules: [
      { id: 'alerts', name: 'Alerts', icon: ShieldAlert, badge: 'Live' },
      { id: 'alert-lifecycle', name: 'Alert Lifecycle', icon: Bell },
      { id: 'incidents', name: 'Incidents', icon: FileText },
      { id: 'investigation-workspace', name: 'Investigation', icon: Microscope }
    ]
  },
  {
    label: 'Telemetry',
    modules: [
      { id: 'log-sources', name: 'Log Sources', icon: Network },
      { id: 'integrations', name: 'Integrations', icon: Settings },
      { id: 'parser-quality', name: 'Parser Quality', icon: Search },
      { id: 'data-quality', name: 'Data Quality', icon: Search },
      { id: 'network-topology', name: 'Network Topology', icon: Globe },
      { id: 'geographic-threat-map', name: 'Geographic Map', icon: Map },
      { id: 'threat-heat-map', name: 'Threat Heat Map', icon: Activity }
    ]
  },
  {
    label: 'Detection and Hunting',
    modules: [
      { id: 'detection-qa', name: 'Detection QA', icon: Crosshair },
      { id: 'mitre-coverage', name: 'MITRE Coverage', icon: ShieldCheck },
      { id: 'threat-hunting', name: 'Threat Hunting', icon: Target },
      { id: 'attack-patterns', name: 'Attack Patterns', icon: Terminal },
      { id: 'anomaly-analytics', name: 'Anomaly Analytics', icon: Sparkles }
    ]
  },
  {
    label: 'Endpoint and Identity',
    modules: [
      { id: 'wazuh-endpoint-visibility', name: 'Wazuh Endpoint', icon: Cpu },
      { id: 'identity-ad-monitoring', name: 'Identity / AD', icon: Key },
      { id: 'asset-management', name: 'Asset Management', icon: Server },
      { id: 'user-risk-profile', name: 'User Risk Profile', icon: Users }
    ]
  },
  {
    label: 'Response',
    modules: [
      { id: 'soar', name: 'SOAR', icon: ShieldAlert },
      { id: 'playbooks', name: 'Playbooks', icon: FileText },
      { id: 'response-queue', name: 'Response Queue', icon: Bell },
      { id: 'containment-exports', name: 'Containment', icon: Cloud }
    ]
  },
  {
    label: 'Risk and Posture',
    modules: [
      { id: 'vulnerability-exposure', name: 'Vulnerability', icon: Target },
      { id: 'security-posture', name: 'Security Posture', icon: ShieldCheck },
      { id: 'threat-intelligence', name: 'Threat Intel', icon: Microscope }
    ]
  },
  {
    label: 'Governance',
    modules: [
      { id: 'compliance-center', name: 'Compliance', icon: FileCheck },
      { id: 'audit-evidence', name: 'Audit Evidence', icon: FileText },
      { id: 'executive-management-pack', name: 'Executive Pack', icon: TrendingUp },
      { id: 'management-signoffs', name: 'Signoffs', icon: Key }
    ]
  },
  {
    label: 'Platform',
    modules: [
      { id: 'backup-restore-dr', name: 'Backup / DR', icon: Cloud },
      { id: 'performance-retention-capacity', name: 'Performance', icon: Activity },
      { id: 'reports', name: 'Reports', icon: FileText },
      { id: 'users-rbac', name: 'Users / RBAC', icon: Lock },
      { id: 'settings', name: 'Settings', icon: Settings }
    ]
  }
];

export default function Sidebar({ activeModule, onNavigate, onOpenDrawer, currentUser, onSignOut }: ShellProps) {
  const actions = useMemo(
    () => [
      { label: 'Open Palette', action: () => onOpenDrawer?.({ kind: 'command', title: 'Command palette', summary: 'Jump to modules, drawers, and live actions.' }) },
      { label: 'Response Queue', action: () => onNavigate?.('response-queue') }
    ],
    [onNavigate, onOpenDrawer]
  );

  return (
    <aside 
      className="flex w-72 shrink-0 flex-col border-r backdrop-blur-xl transition-colors duration-500"
      style={{ 
        backgroundColor: 'var(--theme-bg)', 
        borderColor: 'var(--theme-border)' 
      }}
    >
      <div className="border-b p-5" style={{ borderColor: 'var(--theme-border)' }}>
        <div className="flex items-center gap-3">
          <div className="grid h-10 w-10 place-items-center rounded-xl bg-gradient-to-br from-[var(--theme-primary)] to-[var(--theme-secondary)] shadow-[0_0_20px_var(--theme-primary)] opacity-80">
            <Shield className="h-6 w-6 text-white" />
          </div>
          <div>
            <h1 className="text-lg font-black tracking-tighter text-white uppercase">CyberSOC</h1>
            <p className="text-[10px] font-bold uppercase tracking-widest" style={{ color: 'var(--theme-muted)' }}>Command Core</p>
          </div>
        </div>
      </div>

      <nav className="flex-1 overflow-y-auto custom-scrollbar">
        <div className="p-4 space-y-6">
          <div className="grid gap-2">
            {actions.map((action) => (
              <button
                key={action.label}
                className="flex items-center justify-between rounded-xl border px-4 py-2.5 text-left text-[10px] font-black uppercase tracking-widest transition-all hover:scale-[1.02]"
                style={{ 
                  backgroundColor: 'var(--theme-surface)', 
                  borderColor: 'var(--theme-border)',
                  color: 'var(--theme-muted)'
                }}
                onClick={action.action}
              >
                {action.label}
                <ArrowRight className="h-3 w-3" />
              </button>
            ))}
          </div>

          {groups.map((group) => (
            <div key={group.label} className="space-y-1">
              <div className="px-4 text-[10px] font-black uppercase tracking-[0.3em] mb-2" style={{ color: 'var(--theme-muted)' }}>{group.label}</div>
              <ul className="space-y-0.5">
                {group.modules.map((module) => {
                  const Icon = module.icon;
                  const active = activeModule === module.id;
                  return (
                    <li key={module.id}>
                      <button
                        onClick={() => onNavigate?.(module.id)}
                        className={`group flex w-full items-center justify-between rounded-lg px-4 py-2 text-left transition-all ${
                          active ? 'border-l-2' : ''
                        }`}
                        style={{ 
                          backgroundColor: active ? 'rgba(var(--theme-primary), 0.1)' : 'transparent',
                          borderColor: active ? 'var(--theme-primary)' : 'transparent',
                          color: active ? 'var(--theme-primary)' : 'var(--theme-muted)'
                        }}
                      >
                        <div className="flex items-center gap-3">
                          <Icon className="h-4 w-4" />
                          <span className="text-xs font-bold uppercase tracking-tight">{module.name}</span>
                        </div>
                        {module.badge && (
                          <span 
                            className="rounded-full px-1.5 py-0.5 text-[8px] font-black uppercase tracking-tighter"
                            style={{ backgroundColor: 'var(--theme-accent)', color: 'white' }}
                          >
                            {module.badge}
                          </span>
                        )}
                      </button>
                    </li>
                  );
                })}
              </ul>
            </div>
          ))}
        </div>
      </nav>

      <div className="border-t p-4" style={{ borderColor: 'var(--theme-border)', backgroundColor: 'rgba(0,0,0,0.2)' }}>
        {currentUser && (
          <div className="flex items-center gap-3 px-3 py-3 mb-2 rounded-xl border" style={{ backgroundColor: 'var(--theme-surface)', borderColor: 'var(--theme-border)' }}>
            <div className="h-8 w-8 rounded-full bg-gradient-to-tr from-slate-700 to-slate-600 flex items-center justify-center text-xs font-bold text-white uppercase shadow-lg">
              {currentUser.name?.[0] || 'A'}
            </div>
            <div className="flex-1 min-w-0">
              <div className="text-xs font-black text-white truncate uppercase tracking-tighter">{currentUser.name}</div>
              <div className="text-[10px] font-bold truncate uppercase tracking-widest" style={{ color: 'var(--theme-muted)' }}>{currentUser.role}</div>
            </div>
            <button onClick={onSignOut} className="hover:text-red-400 transition-colors">
              <Lock className="h-3.5 w-3.5" style={{ color: 'var(--theme-muted)' }} />
            </button>
          </div>
        )}
      </div>
    </aside>
  );
}
