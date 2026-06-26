import { useEffect, useState } from 'react';
import { Target, Eye, Activity, ArrowRight } from 'lucide-react';
import { api } from '../../services/api';
import type { HoneyPot, ShellProps } from '../../types';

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

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-3xl font-bold text-white">Deception Technology</h2>
        <p className="text-gray-400 mt-1">Advanced honeypot deployment and threat intelligence</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        {[
          { label: 'Active Honeypots', value: honeypots.length, icon: Target },
          { label: 'Total Interactions', value: totalInteractions, icon: Activity },
          { label: 'Triggered', value: honeypots.filter(h => h.status === 'triggered').length, icon: Eye }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-violet-400/30 hover:bg-violet-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: stat.label,
                  summary: 'Open deception telemetry.',
                  detail: 'Inspect honeypot activity and attacker interaction paths.',
                  module: 'honeypots'
                })
              }
            >
              <Icon className="mb-4 h-8 w-8 text-violet-300" />
              <div className="text-sm text-slate-400">{stat.label}</div>
              <div className="text-3xl font-bold text-white">{stat.value}</div>
              <div className="mt-3 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-slate-400">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {loading ? (
          <div className="col-span-full text-center py-8 text-gray-400">Loading honeypots...</div>
        ) : honeypots.length === 0 ? (
          <div className="col-span-full text-center py-8 text-gray-400">No honeypots deployed</div>
        ) : (
          honeypots.map((honeypot) => (
            <button
              key={honeypot.id}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-4 text-left transition hover:border-violet-400/30 hover:bg-violet-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: honeypot.name,
                  summary: 'Open honeypot telemetry.',
                  detail: `${honeypot.type} • ${honeypot.status} • ${honeypot.interactions} interactions`,
                  module: 'honeypots'
                })
              }
            >
              <div className="flex items-center justify-between mb-3">
                <h4 className="text-white font-semibold">{honeypot.name}</h4>
                <span className={`px-2 py-1 rounded text-xs font-semibold ${
                  honeypot.status === 'triggered' ? 'bg-red-500/20 text-red-400' :
                  honeypot.status === 'active' ? 'bg-green-500/20 text-green-400' :
                  'bg-gray-500/20 text-gray-400'
                }`}>
                  {honeypot.status.toUpperCase()}
                </span>
              </div>

              <div className="space-y-2 mb-4">
                <div className="flex justify-between text-sm">
                  <span className="text-gray-400">Type:</span>
                  <span className="text-white capitalize">{honeypot.type}</span>
                </div>
                <div className="flex justify-between text-sm">
                  <span className="text-gray-400">Interactions:</span>
                  <span className="text-white font-semibold">{honeypot.interactions}</span>
                </div>
                <div className="flex justify-between text-sm">
                  <span className="text-gray-400">Attackers:</span>
                  <span className="text-white">{honeypot.attackers.length}</span>
                </div>
              </div>

              <div className="space-y-2">
                <div className="text-xs text-gray-400">Attack Techniques:</div>
                <div className="flex flex-wrap gap-1">
                  {honeypot.techniques.map((tech, idx) => (
                    <span key={idx} className="px-2 py-1 bg-gray-700 text-gray-300 rounded text-xs">
                      {tech}
                    </span>
                  ))}
                </div>
              </div>
            </button>
          ))
        )}
      </div>
    </div>
  );
}
