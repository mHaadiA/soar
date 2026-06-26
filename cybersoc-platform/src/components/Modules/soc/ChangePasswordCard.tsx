import { useState } from 'react';

type ChangePasswordState = {
  email: string;
  currentPassword: string;
  newPassword: string;
  confirmPassword: string;
};

export default function ChangePasswordCard() {
  const [form, setForm] = useState<ChangePasswordState>({
    email: '',
    currentPassword: '',
    newPassword: '',
    confirmPassword: '',
  });

  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [ok, setOk] = useState(false);

  function update<K extends keyof ChangePasswordState>(key: K, value: ChangePasswordState[K]) {
    setForm((prev) => ({ ...prev, [key]: value }));
  }

  async function submit() {
    setBusy(true);
    setMessage('');
    setOk(false);

    try {
      const response = await fetch('/api/account/change-password', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        credentials: 'include',
        body: JSON.stringify(form),
      });

      const data = await response.json().catch(() => ({}));

      if (!response.ok || !data.success) {
        throw new Error(data.message || 'Password change failed.');
      }

      setOk(true);
      setMessage(data.message || 'Password changed successfully. Please sign out and sign in again.');
      setForm((prev) => ({
        ...prev,
        currentPassword: '',
        newPassword: '',
        confirmPassword: '',
      }));
    } catch (err) {
      setOk(false);
      setMessage(err instanceof Error ? err.message : 'Password change failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-2xl border border-white/10 bg-slate-950/40 p-5 shadow-xl">
      <div className="mb-4">
        <p className="text-xs uppercase tracking-[0.22em] text-cyan-300">Account Security</p>
        <h3 className="mt-2 text-xl font-semibold text-white">Change Password</h3>
        <p className="mt-1 text-sm text-slate-400">
          Change your own CyberSOC password. The backend verifies your current password and stores only a bcrypt hash.
        </p>
      </div>

      <div className="grid gap-3 md:grid-cols-2">
        <label className="text-sm text-slate-300">
          Account email
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            value={form.email}
            onChange={(e) => update('email', e.target.value)}
            placeholder="you@example.com"
            autoComplete="username"
          />
        </label>

        <label className="text-sm text-slate-300">
          Current password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.currentPassword}
            onChange={(e) => update('currentPassword', e.target.value)}
            autoComplete="current-password"
          />
        </label>

        <label className="text-sm text-slate-300">
          New password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.newPassword}
            onChange={(e) => update('newPassword', e.target.value)}
            autoComplete="new-password"
          />
        </label>

        <label className="text-sm text-slate-300">
          Confirm new password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.confirmPassword}
            onChange={(e) => update('confirmPassword', e.target.value)}
            autoComplete="new-password"
          />
        </label>
      </div>

      <div className="mt-4 rounded-xl border border-white/10 bg-slate-900/70 p-3 text-xs text-slate-400">
        Password policy: minimum 12 characters with uppercase, lowercase, number, and symbol.
      </div>

      {message ? (
        <div
          className={`mt-4 rounded-xl border px-3 py-2 text-sm ${
            ok
              ? 'border-emerald-400/30 bg-emerald-500/10 text-emerald-200'
              : 'border-red-400/30 bg-red-500/10 text-red-200'
          }`}
        >
          {message}
        </div>
      ) : null}

      <div className="mt-5 flex flex-wrap gap-3">
        <button
          type="button"
          onClick={submit}
          disabled={busy}
          className="rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950 disabled:cursor-not-allowed disabled:opacity-50"
        >
          {busy ? 'Changing...' : 'Change password'}
        </button>

        <button
          type="button"
          className="rounded-xl border border-white/10 bg-slate-900 px-4 py-2 text-sm text-slate-200"
          onClick={() => {
            setForm({
              email: form.email,
              currentPassword: '',
              newPassword: '',
              confirmPassword: '',
            });
            setMessage('');
            setOk(false);
          }}
        >
          Clear
        </button>
      </div>
    </section>
  );
}
