import { useState } from 'react';
import { Lock, Shield } from 'lucide-react';

interface SignInScreenProps {
  onSubmit: (email: string, password: string) => Promise<void>;
  loading?: boolean;
  error?: string;
}

const CyberSOCLogo = () => (
  <svg width="40" height="40" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
    <path d="M12 2L3 7V12C3 17.55 6.84 22.74 12 24C17.16 22.74 21 17.55 21 12V7L12 2Z" fill="#58A6FF"/>
    <path d="M12 6L7 8.5V12C7 15.23 9.13 18.26 12 19.34C14.87 18.26 17 15.23 17 12V8.5L12 6Z" fill="#0B0E14"/>
    <rect x="10" y="11" width="4" height="1" fill="#58A6FF"/>
    <rect x="10" y="13" width="2" height="1" fill="#58A6FF"/>
  </svg>
);

export default function SignInScreen({ onSubmit, loading, error }: SignInScreenProps) {
  const [email, setEmail] = useState('admin@cybersoc.local');
  const [password, setPassword] = useState('');

  return (
    <div className="min-h-screen bg-soc-bg font-soc-sans text-soc-text">
      <div className="mx-auto flex min-h-screen w-full max-w-5xl items-center px-4 py-10 sm:px-6 lg:px-8">
        <div className="grid w-full gap-4 lg:grid-cols-[1.1fr_0.9fr]">
          {/* Left: product info */}
          <div className="rounded-lg border border-soc-border bg-soc-container p-8">
            <div className="flex items-center gap-3">
              <CyberSOCLogo />
              <div>
                <div className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">CyberSOC</div>
                <h1 className="text-lg font-semibold text-soc-text">Security Operations Center</h1>
              </div>
            </div>

            <h2 className="mt-8 text-3xl font-semibold leading-tight text-soc-text sm:text-4xl">
              Sign in to the live security operations platform.
            </h2>
            <p className="mt-4 max-w-xl text-sm leading-6 text-soc-text-dim">
              Use your bootstrap admin account or a production user account to access the real backend, integrations, and operational modules.
            </p>

            <div className="mt-6 grid gap-2 sm:grid-cols-3">
              {[
                { label: 'Live API', value: 'Connected' },
                { label: 'Postgres', value: 'Protected' },
                { label: 'Telemetry', value: 'Operational' }
              ].map((item) => (
                <div key={item.label} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                  <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{item.label}</div>
                  <div className="mt-1 text-sm font-semibold text-soc-text">{item.value}</div>
                </div>
              ))}
            </div>

            <div className="mt-6 rounded-lg border border-soc-blue/20 bg-soc-blue/5 p-4">
              <div className="flex items-center gap-2 text-soc-blue">
                <Shield className="h-4 w-4" />
                <span className="text-[11px] font-semibold uppercase tracking-widest">Operational note</span>
              </div>
              <p className="mt-2 text-sm leading-6 text-soc-text-dim">
                The app runs against the production database path. Session tokens are stored locally after login and sent with every API request.
              </p>
            </div>
          </div>

          {/* Right: sign-in form */}
          <div className="rounded-lg border border-soc-border bg-soc-surface p-8">
            <div className="flex items-center gap-2 text-soc-blue">
              <Lock className="h-4 w-4" />
              <span className="text-[11px] font-semibold uppercase tracking-widest">Authentication</span>
            </div>
            <h3 className="mt-2 text-xl font-semibold text-soc-text">Sign in</h3>
            <p className="mt-1.5 text-sm leading-6 text-soc-text-dim">
              Authenticate to load the dashboard, integrations, and operational modules.
            </p>

            <form
              className="mt-6 space-y-4"
              onSubmit={(e) => {
                e.preventDefault();
                void onSubmit(email, password);
              }}
            >
              <label className="block space-y-1.5">
                <span className="text-xs font-semibold text-soc-text-dim">Email</span>
                <input
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className="h-10 w-full rounded-lg border border-soc-border bg-soc-container px-3 text-sm text-soc-text outline-none transition placeholder:text-soc-border-light focus:border-soc-blue/60"
                  placeholder="admin@cybersoc.local"
                  type="email"
                />
              </label>
              <label className="block space-y-1.5">
                <span className="text-xs font-semibold text-soc-text-dim">Password</span>
                <input
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className="h-10 w-full rounded-lg border border-soc-border bg-soc-container px-3 text-sm text-soc-text outline-none transition placeholder:text-soc-border-light focus:border-soc-blue/60"
                  placeholder="Password"
                  type="password"
                />
              </label>

              {error && (
                <div className="rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{error}</div>
              )}

              <button
                type="submit"
                disabled={loading}
                className="flex h-10 w-full items-center justify-center gap-2 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-70"
              >
                <Shield className="h-4 w-4" />
                {loading ? 'Signing in…' : 'Sign in'}
              </button>
            </form>
          </div>
        </div>
      </div>
    </div>
  );
}
