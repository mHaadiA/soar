import { useState } from 'react';
import { Bell, RefreshCw, Search, Shield, User, Zap, Command } from 'lucide-react';
import type { ModuleId, ShellProps } from '../../types';

interface HeaderProps extends ShellProps {
  activeModule: ModuleId;
  activeMode: 'observe' | 'assist' | 'containment';
  lastRefreshed: Date;
  onToggleCommandPalette: () => void;
  onToggleMode: () => void;
}

const moduleLabels: Record<ModuleId, string> = {
  dashboard: 'Mission Control',
  alerts: 'Alerts',
  incidents: 'Incidents',
  executive: 'Executive Analytics',
  'zero-trust': 'Zero Trust',
  'threat-intel': 'Threat Intelligence',
  'threat-hunting': 'Threat Hunting',
  forensics: 'Digital Forensics',
  assets: 'Assets & Endpoints',
  honeypots: 'Honeypots',
  compliance: 'Compliance',
  integrations: 'Integrations',
  cloud: 'Cloud Security',
  users: 'User Management',
  reports: 'Reports',
  licensing: 'Licensing',
  settings: 'Settings'
};

const modeColors: Record<'observe' | 'assist' | 'containment', string> = {
  observe:     'bg-soc-blue/10 text-soc-blue border-soc-blue/20',
  assist:      'bg-soc-amber/10 text-soc-amber border-soc-amber/20',
  containment: 'bg-soc-red/10 text-soc-red border-soc-red/20',
};

export default function Header({
  activeModule,
  activeMode,
  lastRefreshed,
  onNavigate,
  onOpenDrawer,
  onRefresh,
  currentUser,
  onToggleCommandPalette,
  onToggleMode
}: HeaderProps) {
  const [query, setQuery] = useState('');

  return (
    <header className="flex h-14 shrink-0 items-center justify-between border-b border-soc-border bg-soc-surface px-4 gap-3">
      {/* Left: breadcrumb */}
      <div className="flex items-center gap-2 min-w-0">
        <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">CyberSOC</span>
        <span className="text-soc-border">/</span>
        <span className="text-sm font-semibold text-soc-text truncate">{moduleLabels[activeModule]}</span>
      </div>

      {/* Center: search */}
      <div className="relative hidden w-64 md:block lg:w-80">
        <Search className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-soc-border-light" />
        <input
          type="text"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              onOpenDrawer?.({
                kind: 'command',
                title: query ? `Search: ${query}` : 'Command palette',
                summary: query ? `Search request queued for ${query}.` : 'Open the command palette to jump to modules and actions.',
                detail: 'Use quick links to move to threat intel, assets, reports, or settings.'
              });
              onToggleCommandPalette();
            }
          }}
          placeholder="Search threats, assets, IOCs…"
          className="h-8 w-full rounded-lg border border-soc-border bg-soc-container pl-8 pr-3 text-sm text-soc-text outline-none transition placeholder:text-soc-border-light focus:border-soc-blue/60"
        />
      </div>

      {/* Right: actions */}
      <div className="flex items-center gap-1.5">
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-2.5 text-xs font-medium text-soc-text-dim transition hover:border-soc-blue/40 hover:text-soc-text"
          onClick={onToggleCommandPalette}
          title="Command palette (Ctrl+K)"
        >
          <Command className="h-3.5 w-3.5" />
          <span className="hidden sm:inline">Palette</span>
        </button>

        <button
          className={`flex h-8 items-center gap-1.5 rounded-lg border px-2.5 text-xs font-medium transition ${modeColors[activeMode]}`}
          onClick={onToggleMode}
          title="Toggle autonomy mode"
        >
          <Shield className="h-3.5 w-3.5" />
          <span className="capitalize">{activeMode}</span>
        </button>

        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-red/20 bg-soc-red/10 px-2.5 text-xs font-medium text-soc-red transition hover:bg-soc-red/20"
          onClick={() =>
            onOpenDrawer?.({
              kind: 'approval',
              title: 'Emergency containment',
              summary: 'Open the kill switch review flow. This changes UI autonomy mode and records an approval action.',
              detail: 'This control is a truthful UI action. It does not interrupt production traffic or backend services.'
            })
          }
        >
          <Zap className="h-3.5 w-3.5" />
          <span className="hidden sm:inline">Kill Switch</span>
        </button>

        <button
          className="flex h-8 w-8 items-center justify-center rounded-lg border border-soc-border text-soc-text-dim transition hover:bg-soc-container hover:text-soc-text"
          onClick={onRefresh}
          title={`Refresh telemetry · Last: ${lastRefreshed.toLocaleTimeString()}`}
        >
          <RefreshCw className="h-3.5 w-3.5" />
        </button>

        <button
          className="relative flex h-8 w-8 items-center justify-center rounded-lg border border-soc-border text-soc-text-dim transition hover:bg-soc-container hover:text-soc-text"
          onClick={() =>
            onOpenDrawer?.({
              kind: 'packet',
              title: 'Live telemetry',
              summary: 'Inspect the latest event bundle and module state.',
              detail: 'Telemetry bundle includes Wazuh, MISP, TheHive, Cortex, and dashboard refresh timestamps.'
            })
          }
        >
          <Bell className="h-3.5 w-3.5" />
          <span className="absolute -right-0.5 -top-0.5 h-2 w-2 rounded-full bg-soc-amber" />
        </button>

        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-2.5 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
          onClick={() => onNavigate?.('settings')}
        >
          <User className="h-3.5 w-3.5" />
          <span className="hidden lg:inline">{currentUser?.email?.split('@')[0] || 'Admin'}</span>
        </button>
      </div>
    </header>
  );
}
