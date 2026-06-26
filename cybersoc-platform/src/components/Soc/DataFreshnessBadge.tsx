import StatusPill from './StatusPill';

export default function DataFreshnessBadge({
  generatedAt,
  freshnessMinutes
}: {
  generatedAt: string;
  freshnessMinutes?: number | null;
}) {
  const stale = typeof freshnessMinutes === 'number' && freshnessMinutes > 30;
  return (
    <div className="flex flex-wrap items-center gap-2 text-xs text-slate-300">
      <StatusPill state={stale ? 'stale' : 'fresh'} />
      <span>Generated: {new Date(generatedAt).toLocaleString()}</span>
      {typeof freshnessMinutes === 'number' ? <span>Event freshness: {freshnessMinutes}m</span> : <span>Event freshness unknown</span>}
    </div>
  );
}
