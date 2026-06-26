import { useState } from 'react';
import { Lock, Shield, Sparkles } from 'lucide-react';

interface SignInScreenProps {
  onSubmit: (email: string, password: string) => Promise<void>;
  loading?: boolean;
  error?: string;
}

export default function SignInScreen({ onSubmit, loading, error }: SignInScreenProps) {
  const [email, setEmail] = useState('admin@cybersoc.local');
  const [password, setPassword] = useState('');

  return (
    <div className="min-h-screen bg-slate-950 text-white">
      <div className="fixed inset-0 -z-10 bg-[radial-gradient(circle_at_top_left,_rgba(34,211,238,0.18),_transparent_34%),radial-gradient(circle_at_bottom_right,_rgba(59,130,246,0.14),_transparent_28%),linear-gradient(180deg,#020617_0%,#020617_45%,#07111f_100%)]" />
      <div className="mx-auto flex min-h-screen w-full max-w-6xl items-center px-4 py-10 sm:px-6 lg:px-8">
        <div className="grid w-full gap-6 lg:grid-cols-[1.05fr_0.95fr]">
          <div className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-8 shadow-[0_30px_100px_rgba(0,0,0,0.35)] backdrop-blur-xl">
            <div className="flex items-center gap-3">
              <div className="grid h-12 w-12 place-items-center rounded-2xl bg-gradient-to-br from-cyan-400 to-blue-600 shadow-[0_0_30px_rgba(34,211,238,0.3)]">
                <Shield className="h-7 w-7 text-white" />
              </div>
              <div>
                <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">CyberSOC</div>
                <h1 className="text-3xl font-semibold">Command Center</h1>
              </div>
            </div>

            <h2 className="mt-10 text-4xl font-semibold leading-tight sm:text-5xl">
              Sign in to the live security operations platform.
            </h2>
            <p className="mt-5 max-w-xl text-sm leading-6 text-slate-300">
              Use your bootstrap admin account or a production user account to access the real backend, integrations, and operational modules.
            </p>

            <div className="mt-8 grid gap-3 sm:grid-cols-3">
              {[
                { label: 'Live API', value: 'Connected' },
                { label: 'Postgres', value: 'Protected' },
                { label: 'Telemetry', value: 'Operational' }
              ].map((item) => (
                <div key={item.label} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                  <div className="text-xs uppercase tracking-[0.24em] text-slate-400">{item.label}</div>
                  <div className="mt-2 text-lg font-semibold text-white">{item.value}</div>
                </div>
              ))}
            </div>

            <div className="mt-8 rounded-3xl border border-cyan-400/15 bg-cyan-400/10 p-5">
              <div className="flex items-center gap-2 text-cyan-200">
                <Sparkles className="h-4 w-4" />
                <span className="text-xs uppercase tracking-[0.24em]">Operational note</span>
              </div>
              <p className="mt-3 text-sm leading-6 text-slate-200">
                The app now runs against the production database path. Session tokens are stored locally after login and are sent with every API request.
              </p>
            </div>
          </div>

          <div className="rounded-[2rem] border border-white/10 bg-slate-950/90 p-8 shadow-[0_30px_100px_rgba(0,0,0,0.42)] backdrop-blur-xl">
            <div className="flex items-center gap-3 text-cyan-200">
              <Lock className="h-5 w-5" />
              <span className="text-xs uppercase tracking-[0.3em]">Authentication</span>
            </div>
            <h3 className="mt-3 text-2xl font-semibold">Sign in</h3>
            <p className="mt-2 text-sm leading-6 text-slate-400">
              Authenticate to load the real dashboard, integrations, and operational modules.
            </p>

            <form
              className="mt-8 space-y-4"
              onSubmit={(event) => {
                event.preventDefault();
                void onSubmit(email, password);
              }}
            >
              <label className="block">
                <span className="text-sm text-slate-300">Email</span>
                <input
                  value={email}
                  onChange={(event) => setEmail(event.target.value)}
                  className="mt-2 w-full rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-white outline-none transition placeholder:text-slate-500 focus:border-cyan-400/40"
                  placeholder="admin@cybersoc.local"
                  type="email"
                />
              </label>
              <label className="block">
                <span className="text-sm text-slate-300">Password</span>
                <input
                  value={password}
                  onChange={(event) => setPassword(event.target.value)}
                  className="mt-2 w-full rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-white outline-none transition placeholder:text-slate-500 focus:border-cyan-400/40"
                  placeholder="Password"
                  type="password"
                />
              </label>

              {error ? (
                <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{error}</div>
              ) : null}

              <button
                type="submit"
                disabled={loading}
                className="flex w-full items-center justify-center gap-2 rounded-2xl border border-cyan-400/20 bg-cyan-400/15 px-4 py-3 text-sm font-medium text-cyan-100 transition hover:bg-cyan-400/20 disabled:cursor-not-allowed disabled:opacity-70"
              >
                <Shield className="h-4 w-4" />
                {loading ? 'Signing in...' : 'Sign in'}
              </button>
            </form>
          </div>
        </div>
      </div>
    </div>
  );
}
