export default function StatusPill({ state }: { state: string }) {
  const normalized = state.toLowerCase();
  const cls =
    normalized === 'critical' || normalized === 'failed' || normalized === 'error'
      ? 'border-rose-400/30 bg-rose-500/15 text-rose-200'
      : normalized === 'attention' || normalized === 'warning' || normalized === 'stale'
        ? 'border-amber-400/30 bg-amber-500/15 text-amber-200'
        : normalized === 'watch'
          ? 'border-cyan-400/30 bg-cyan-500/15 text-cyan-200'
          : 'border-emerald-400/30 bg-emerald-500/15 text-emerald-200';

  return <span className={`rounded-full border px-3 py-1 text-xs uppercase tracking-[0.16em] ${cls}`}>{state}</span>;
}
