import { useState } from 'react';
import {
  RefreshCw,
  Search,
  Zap,
  Activity,
  AlertTriangle,
  Shield,
  Command
} from 'lucide-react';
import type { ModuleId, ShellProps } from '../../types';

interface HeaderProps extends ShellProps {
  activeModule: ModuleId;
  activeMode: 'observe' | 'assist' | 'containment';
  lastRefreshed: Date;
  onToggleCommandPalette: () => void;
  onToggleMode: () => void;
}

export default function Header({
  onNavigate,
  onRefresh,
  onToggleMode,
  onToggleCommandPalette,
  globalSearch = '',
  onGlobalSearchChange,
  roleView = 'L1',
  onRoleViewChange,
  shellStatus
}: HeaderProps) {
  const [timeRange, setTimeRange] = useState('24h');

  return (
    <header 
      className="sticky top-0 z-40 border-b px-6 py-3 backdrop-blur-xl transition-colors duration-500"
      style={{ 
        backgroundColor: 'var(--theme-surface)', 
        borderColor: 'var(--theme-border)' 
      }}
    >
      <div className="flex items-center justify-between gap-6">
        <div className="flex items-center gap-6 flex-1">
          <div className="flex items-center gap-3 pr-6 border-r" style={{ borderColor: 'var(--theme-border)' }}>
            <div className="flex items-center gap-2 px-3 py-1.5 rounded-lg bg-red-500/10 border border-red-500/20">
              <AlertTriangle className="h-4 w-4 text-red-400" />
              <span className="text-xs font-bold text-red-400">{shellStatus?.criticalAlerts ?? 0}</span>
            </div>
            <div className="flex items-center gap-2 px-3 py-1.5 rounded-lg" style={{ backgroundColor: 'rgba(var(--theme-primary), 0.1)', border: '1px solid rgba(var(--theme-primary), 0.2)' }}>
              <Activity className="h-4 w-4" style={{ color: 'var(--theme-primary)' }} />
              <span className="text-xs font-bold" style={{ color: 'var(--theme-primary)' }}>{shellStatus?.activeThreats ?? 0}</span>
            </div>
          </div>

          <div className="relative flex-1 max-w-md group">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 transition-colors" style={{ color: 'var(--theme-muted)' }} />
            <input
              id="cybersoc-global-search"
              type="text"
              placeholder="Search assets, alerts, IOCs..."
              className="w-full border rounded-xl py-2 pl-10 pr-4 text-sm outline-none transition-all placeholder:text-slate-600"
              style={{ 
                backgroundColor: 'var(--theme-bg)', 
                borderColor: 'var(--theme-border)',
                color: 'var(--theme-text)'
              }}
              value={globalSearch}
              onChange={(e) => onGlobalSearchChange?.(e.target.value)}
            />
          </div>

          <nav className="flex items-center gap-1 p-1 rounded-xl border" style={{ backgroundColor: 'var(--theme-bg)', borderColor: 'var(--theme-border)' }}>
            {['24h', '7d', '30d'].map((range) => (
              <button
                key={range}
                onClick={() => setTimeRange(range)}
                className={`px-3 py-1.5 rounded-lg text-[10px] font-black uppercase tracking-wider transition-all ${
                  timeRange === range ? 'shadow-lg' : ''
                }`}
                style={{ 
                  backgroundColor: timeRange === range ? 'var(--theme-primary)' : 'transparent',
                  color: timeRange === range ? 'var(--theme-bg)' : 'var(--theme-muted)'
                }}
              >
                {range}
              </button>
            ))}
          </nav>
        </div>

        <div className="flex items-center gap-3">
          <div className="flex items-center gap-2 px-3 py-1.5 rounded-xl border" style={{ backgroundColor: 'var(--theme-bg)', borderColor: 'var(--theme-border)' }}>
            <div className={`h-1.5 w-1.5 rounded-full ${shellStatus?.systemHealth === 'degraded' ? 'bg-amber-400' : 'bg-emerald-500'} animate-pulse`} />
            <span className={`text-[10px] font-black uppercase tracking-widest ${shellStatus?.systemHealth === 'degraded' ? 'text-amber-300' : 'text-emerald-500'}`}>
              {shellStatus?.systemHealth || 'Unknown'}
            </span>
          </div>

          <div className="hidden sm:flex items-center gap-1 p-1 rounded-xl border" style={{ backgroundColor: 'var(--theme-bg)', borderColor: 'var(--theme-border)' }}>
            {(['L1', 'L2', 'Manager'] as const).map((role) => (
              <button
                key={role}
                onClick={() => onRoleViewChange?.(role)}
                className="px-3 py-1.5 rounded-lg text-[10px] font-black uppercase tracking-wider transition-all"
                style={{
                  backgroundColor: roleView === role ? 'var(--theme-primary)' : 'transparent',
                  color: roleView === role ? 'var(--theme-bg)' : 'var(--theme-muted)'
                }}
              >
                {role}
              </button>
            ))}
          </div>

          <button
            onClick={() => onNavigate?.('settings')}
            className="flex items-center gap-2 px-4 py-2 rounded-xl font-black text-[10px] uppercase tracking-widest transition-all shadow-xl"
            style={{ 
              backgroundColor: 'var(--theme-primary)',
              color: 'var(--theme-bg)'
            }}
          >
            <Zap className="h-3.5 w-3.5" />
            Control
          </button>

          <button
            onClick={onToggleCommandPalette}
            className="p-2 rounded-xl border transition-all"
            style={{
              backgroundColor: 'var(--theme-bg)',
              borderColor: 'var(--theme-border)',
              color: 'var(--theme-muted)'
            }}
            aria-label="Open command palette"
          >
            <Command className="h-4 w-4" />
          </button>
          
          <button
            onClick={onRefresh}
            className="p-2 rounded-xl border transition-all"
            style={{ 
              backgroundColor: 'var(--theme-bg)',
              borderColor: 'var(--theme-border)',
              color: 'var(--theme-muted)'
            }}
          >
            <RefreshCw className="h-4 w-4" />
          </button>

          <button
            onClick={onToggleMode}
            className="flex items-center justify-center p-2 rounded-xl border transition-colors"
            style={{ 
              backgroundColor: 'var(--theme-bg)',
              borderColor: 'var(--theme-border)',
              color: 'var(--theme-accent)'
            }}
          >
            <Shield className="h-4 w-4" />
          </button>
        </div>
      </div>
    </header>
  );
}
