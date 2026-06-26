import { useEffect, useState } from 'react';
import { Target, Eye, Activity } from 'lucide-react';
import { api } from '../../services/api';
import type { HoneyPot, ShellProps } from '../../types';

function statusBadge(status: string) {
  const cls = status === 'triggered'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : status === 'active'
      ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400'
      : 'border-soc-border bg-soc-surface text-soc-border-light';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{status}</span>;
}

export default function Honeypots({ onOpenDrawer }: ShellProps) {
  const [honeypots, setHoneypots] = useState<HoneyPot[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async () => {
      try {
        const data = await api.getHoneypots();
        setHoneypots(data);
      } catch (error) {
        console.error('Error fetching honeypots:', error);
      } finally {
        setLoading(false);
      }
    };
    fetchData();
    const interval = setInterval(fetchData, 15000);
    return () => clearInterval(interval);
  }, []);

  const totalInteractions = honeypots.reduce((sum, hp) => sum + hp.interactions, 0);
  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div>
        <h2 className="text-lg font-semibold text-soc-text">Deception Technology</h2>
        <p className="mt-0.5 text-sm text-soc-text-dim">Honeypot deployment, threat intelligence, and attacker interaction monitoring.</p>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-3">
        {[
          { label: 'Active Honeypots', value: honeypots.length, icon: Target, accent: 'text-soc-blue' },
          { label: 'Total Interactions', value: totalInteractions, icon: Activity, accent: 'text-soc-amber' },
          { label: 'Triggered', value: honeypots.filter((h) => h.status === 'triggered').length, icon: Eye, accent: 'text-soc-red' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <button
              key={stat.label}
              className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`}
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: 'Open deception telemetry.', detail: 'Inspect honeypot activity and attacker paths.', module: 'honeypots' })}
            >
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </button>
          );
        })}
      </div>

      {/* Honeypot cards */}
      {loading ? (
        <div className="rounded-lg border border-soc-border bg-soc-surface p-8 text-center text-sm text-soc-border-light">Loading honeypots…</div>
      ) : honeypots.length === 0 ? (
        <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-8 text-center text-sm text-soc-border-light">No honeypots deployed.</div>
      ) : (
        <div className="grid gap-3 md:grid-cols-2 lg:grid-cols-3">
          {honeypots.map((honeypot) => (
            <button
              key={honeypot.id}
              className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`}
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: honeypot.name, summary: 'Honeypot telemetry.', detail: `${honeypot.type} · ${honeypot.status} · ${honeypot.interactions} interactions`, module: 'honeypots' })}
            >
              <div className="mb-3 flex items-center justify-between">
                <span className="text-sm font-semibold text-soc-text">{honeypot.name}</span>
                {statusBadge(honeypot.status)}
              </div>
              <div className="space-y-1.5 text-xs">
                <div className="flex justify-between">
                  <span className="text-soc-border-light">Type</span>
                  <span className="font-medium capitalize text-soc-text">{honeypot.type}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-soc-border-light">Interactions</span>
                  <span className="font-semibold text-soc-text">{honeypot.interactions}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-soc-border-light">Attackers</span>
                  <span className="font-medium text-soc-text">{honeypot.attackers.length}</span>
                </div>
              </div>
              {honeypot.techniques.length > 0 && (
                <div className="mt-3">
                  <div className="mb-1.5 text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">Techniques</div>
                  <div className="flex flex-wrap gap-1">
                    {honeypot.techniques.map((tech, i) => (
                      <span key={i} className="rounded border border-soc-border bg-soc-surface px-1.5 py-0.5 text-[10px] text-soc-text-dim">{tech}</span>
                    ))}
                  </div>
                </div>
              )}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
