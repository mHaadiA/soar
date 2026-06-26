import { useEffect, useState, type FormEvent } from 'react';
import { Gauge, Link as LinkIcon, Settings2, Palette, Check, ShieldCheck } from 'lucide-react';
import { api } from '../../../services/api';
import { applyTheme, getStoredTheme, themes, type ThemeId } from '../../../lib/theme-manager';
import type { ShellProps, SocEnvelope } from '../../../types';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import WorkspaceShell from '../../Soc/WorkspaceShell';

function summarizeValue(value: unknown) {
  if (value == null || value === '') {
    return 'Unavailable';
  }

  if (Array.isArray(value)) {
    return value.length ? value.join(', ') : 'None';
  }

  if (typeof value === 'object') {
    const entries = Object.entries(value as Record<string, unknown>);
    return entries.length
      ? entries.slice(0, 6).map(([key, entryValue]) => `${key}: ${String(entryValue ?? 'Unavailable')}`).join(' | ')
      : 'No structured values';
  }

  return String(value);
}

export default function SettingsControlPlane({ onNavigate, onOpenDrawer, currentUser, onSignOut }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [activeTheme, setActiveTheme] = useState<ThemeId>(getStoredTheme());
  const [passwordForm, setPasswordForm] = useState({
    currentPassword: '',
    newPassword: '',
    confirmPassword: ''
  });
  const [passwordError, setPasswordError] = useState('');
  const [passwordSuccess, setPasswordSuccess] = useState('');
  const [submittingPassword, setSubmittingPassword] = useState(false);

  useEffect(() => {
    void api.getSocSettings().then((response) => setPayload(response as SocEnvelope<Record<string, unknown>>)).catch(() => setPayload(null));
  }, []);

  const handleThemeChange = (id: ThemeId) => {
    setActiveTheme(id);
    applyTheme(id);
  };

  const handlePasswordFieldChange = (field: 'currentPassword' | 'newPassword' | 'confirmPassword', value: string) => {
    setPasswordForm((current) => ({
      ...current,
      [field]: value
    }));
    setPasswordError('');
    setPasswordSuccess('');
  };

  const handlePasswordSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    setPasswordError('');
    setPasswordSuccess('');

    if (!passwordForm.currentPassword || !passwordForm.newPassword || !passwordForm.confirmPassword) {
      setPasswordError('Current password, new password, and confirmation are required.');
      return;
    }

    setSubmittingPassword(true);

    try {
      const result = await api.changePassword({
        ...passwordForm,
        email: currentUser?.email || ''
      });
      setPasswordSuccess(result.message);
      setPasswordForm({
        currentPassword: '',
        newPassword: '',
        confirmPassword: ''
      });
    } catch (error) {
      setPasswordError(error instanceof Error ? error.message : 'Password change failed.');
    } finally {
      setSubmittingPassword(false);
    }
  };

  const data = (payload?.data || {}) as Record<string, unknown>;
  const settings = (Array.isArray(data.settings) ? data.settings : []) as Array<Record<string, unknown>>;
  const serviceStatus = (Array.isArray(data.serviceStatus) ? data.serviceStatus : []) as Array<Record<string, unknown>>;
  const versions = (data.versions && typeof data.versions === 'object' ? data.versions : {}) as Record<string, unknown>;
  const datasourceStatus = (data.datasourceStatus && typeof data.datasourceStatus === 'object' ? data.datasourceStatus : {}) as Record<string, unknown>;

  return (
    <WorkspaceShell
      title="Settings and Configuration"
      subtitle="Production-safe UI settings, Grafana linkage, Wazuh/API status, datasource posture, automation status, and version visibility."
    >
      <div className="flex flex-wrap items-center gap-3">
        <DataFreshnessBadge generatedAt={payload?.generatedAt || new Date().toISOString()} freshnessMinutes={null} />
        <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
          {payload?.freshness.status || 'empty'}
        </span>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
          {[
          { label: 'UI Mode', value: String(data.uiMode || 'unknown'), icon: Settings2, key: 'ui_mode' },
          { label: 'Grafana URL', value: String(data.grafanaUrl || '/grafana'), icon: LinkIcon, key: 'grafana_url' },
          { label: 'Frontend', value: String(versions.frontend || 'unknown'), icon: Gauge, key: 'frontend_version' },
          { label: 'Backend', value: String(versions.backend || 'unknown'), icon: Gauge, key: 'backend_version' }
        ].map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.label}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-5 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: item.label,
                  summary: 'Configuration detail and provenance.',
                  detail: item.value,
                  module: 'settings',
                  context: {
                    setting_key: item.key,
                    current_value: item.value,
                    source: 'api/soc/settings',
                    last_checked: payload?.generatedAt || '',
                    recommended_action: item.label === 'Grafana URL' ? 'Validate dashboard reachability and reverse proxy health.' : 'Review the configuration source of truth.'
                  }
                })
              }
            >
              <div className="flex items-center justify-between">
                <div className="text-xs uppercase tracking-[0.22em] text-slate-400">{item.label}</div>
                <Icon className="h-4 w-4 text-cyan-300" />
              </div>
              <div className="mt-3 break-all text-lg font-semibold text-white">{item.value}</div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[0.95fr_1.05fr]">
        <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
          <div className="flex items-center gap-2 mb-4">
             <Palette className="h-5 w-5 text-cyan-300" />
             <h3 className="text-lg font-semibold text-white">Theme Customization</h3>
          </div>
          
          <div className="grid grid-cols-2 gap-3 mb-6">
            {themes.map(t => (
              <button
                key={t.id}
                onClick={() => handleThemeChange(t.id)}
                className={`relative flex flex-col items-start p-3 rounded-2xl border transition-all ${
                  activeTheme === t.id ? 'border-cyan-400 bg-cyan-400/10' : 'border-white/5 bg-slate-950/40 hover:bg-white/5'
                }`}
              >
                <div className="flex w-full items-center justify-between mb-2">
                   <span className="text-[10px] font-bold uppercase text-slate-300">{t.name}</span>
                   {activeTheme === t.id && <Check className="h-3 w-3 text-cyan-400" />}
                </div>
                <div className="flex gap-1">
                   <div className="h-3 w-3 rounded-full" style={{ backgroundColor: t.colors.primary }} />
                   <div className="h-3 w-3 rounded-full" style={{ backgroundColor: t.colors.secondary }} />
                   <div className="h-3 w-3 rounded-full" style={{ backgroundColor: t.colors.bg }} />
                </div>
              </button>
            ))}
          </div>

          <h3 className="text-lg font-semibold text-white">Platform Summary</h3>
          <div className="mt-4 space-y-3 text-sm text-slate-300">
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">Wazuh manager/API status: {String(data.wazuhManagerStatus || 'not_configured')}</div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">SOAR enforcement mode: {String(data.soarEnforcementMode || 'unconfigured')}</div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">Retention policy: {typeof data.retentionPolicy === 'object' ? 'Configured' : String(data.retentionPolicy || 'unconfigured')}</div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">Datasource status: {String(datasourceStatus.connected || 0)} connected / {String(datasourceStatus.total || 0)} total</div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">Refresh interval: {String(data.refreshIntervalSeconds || 30)} seconds</div>
            <button
              className="w-full rounded-2xl border border-cyan-400/20 bg-cyan-400/10 px-4 py-3 text-sm font-medium text-cyan-100 transition hover:bg-cyan-400/15"
              onClick={() => onNavigate?.('reports')}
            >
              Open reports and evidence
            </button>
          </div>
        </section>

        <div className="space-y-6">
          <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <div className="mb-4 flex items-center gap-2">
              <ShieldCheck className="h-5 w-5 text-cyan-300" />
              <div>
                <h3 className="text-lg font-semibold text-white">Account Security</h3>
                <p className="mt-1 text-sm text-slate-400">Change Password is visible in the active Settings workspace and uses the production backend endpoint.</p>
              </div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-sm text-slate-300">
              Signed in as {currentUser?.email || 'unknown user'}.
            </div>
            <form className="mt-4 space-y-4" onSubmit={handlePasswordSubmit}>
              <label className="block">
                <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">Current Password</span>
                <input
                  type="password"
                  value={passwordForm.currentPassword}
                  onChange={(event) => handlePasswordFieldChange('currentPassword', event.target.value)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/30"
                  autoComplete="current-password"
                />
              </label>
              <label className="block">
                <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">New Password</span>
                <input
                  type="password"
                  value={passwordForm.newPassword}
                  onChange={(event) => handlePasswordFieldChange('newPassword', event.target.value)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/30"
                  autoComplete="new-password"
                />
              </label>
              <label className="block">
                <span className="mb-2 block text-xs uppercase tracking-[0.18em] text-slate-500">Confirm New Password</span>
                <input
                  type="password"
                  value={passwordForm.confirmPassword}
                  onChange={(event) => handlePasswordFieldChange('confirmPassword', event.target.value)}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/50 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/30"
                  autoComplete="new-password"
                />
              </label>
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-xs leading-6 text-slate-400">
                Passwords must be at least 12 characters and include uppercase, lowercase, number, and symbol.
              </div>
              {passwordError ? (
                <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-200">
                  {passwordError}
                </div>
              ) : null}
              {passwordSuccess ? (
                <div className="rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-200">
                  {passwordSuccess}
                </div>
              ) : null}
              <div className="flex flex-wrap gap-3">
                <button
                  type="submit"
                  disabled={submittingPassword}
                  className={`rounded-2xl px-4 py-3 text-sm font-medium transition ${
                    submittingPassword
                      ? 'cursor-not-allowed bg-slate-700 text-slate-300'
                      : 'bg-cyan-400 text-slate-950 hover:bg-cyan-300'
                  }`}
                >
                  {submittingPassword ? 'Changing password...' : 'Change Password'}
                </button>
                {passwordSuccess ? (
                  <button
                    type="button"
                    className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:bg-white/10"
                    onClick={() => onSignOut?.()}
                  >
                    Sign Out Now
                  </button>
                ) : null}
              </div>
            </form>
          </section>

          <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <h3 className="text-lg font-semibold text-white">Service and Integration Status</h3>
            <p className="mt-1 text-sm text-slate-400">Configured, not configured, and runtime-risk context from the backend settings control plane.</p>
            <div className="mt-4 space-y-3">
              {serviceStatus.map((item) => (
                <button
                  key={String(item.key)}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() =>
                    onOpenDrawer?.({
                      kind: 'packet',
                      title: String(item.label || item.key),
                      summary: summarizeValue(item.risk),
                      detail: summarizeValue(item.value),
                      module: 'settings',
                      context: {
                        key: String(item.key || ''),
                        current_value: item.value as never,
                        source: String(item.source || 'api/soc/settings'),
                        last_checked: String(item.lastChecked || payload?.generatedAt || ''),
                        risk_warning: String(item.risk || ''),
                        recommended_action: String(item.recommendedAction || '')
                      }
                    })
                  }
                >
                  <div>
                    <div className="font-medium text-white">{String(item.label || item.key)}</div>
                    <div className="mt-1 text-sm text-slate-400">{String(item.source || 'api/soc/settings')}</div>
                  </div>
                  <div className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-200">
                    {summarizeValue(item.value)}
                  </div>
                </button>
              ))}
              {!serviceStatus.length ? (
                <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                  No service-status rows were returned from the backend.
                </div>
              ) : null}
            </div>
          </section>

          <section className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-5">
            <h3 className="text-lg font-semibold text-white">Non-Sensitive Settings</h3>
            <div className="mt-4 overflow-x-auto">
              <table className="w-full min-w-[720px]">
                <thead>
                  <tr className="border-b border-white/10 text-left text-xs uppercase tracking-[0.2em] text-slate-500">
                    <th className="px-3 py-3">Key</th>
                    <th className="px-3 py-3">Category</th>
                    <th className="px-3 py-3">Value</th>
                    <th className="px-3 py-3">Updated</th>
                  </tr>
                </thead>
                <tbody>
                  {settings.map((row) => (
                    <tr
                      key={String(row.key)}
                      className="cursor-pointer border-b border-white/5 text-sm text-slate-200 transition hover:bg-white/5"
                      onClick={() =>
                        onOpenDrawer?.({
                          kind: 'packet',
                          title: String(row.key),
                          summary: String(row.description || 'Non-sensitive configuration value.'),
                          detail: summarizeValue(row.value),
                          module: 'settings',
                          context: {
                            setting_key: String(row.key),
                            category: String(row.category || ''),
                            current_value: row.value as never,
                            source: 'system_settings',
                            last_checked: String(row.updatedAt || payload?.generatedAt || ''),
                            risk_warning: String(row.description || 'Review source ownership and automation impact.'),
                            recommended_action: 'Validate this setting against current backend and integration posture.'
                          }
                        })
                      }
                    >
                      <td className="px-3 py-3">{String(row.key)}</td>
                      <td className="px-3 py-3">{String(row.category || '')}</td>
                      <td className="px-3 py-3">{summarizeValue(row.value)}</td>
                      <td className="px-3 py-3">{row.updatedAt ? new Date(String(row.updatedAt)).toLocaleString() : 'Unknown'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        </div>
      </div>
    </WorkspaceShell>
  );
}
