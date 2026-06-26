export default function SourceProvenance({ sourceViews, warnings }: { sourceViews: string[]; warnings: string[] }) {
  return (
    <div className="space-y-3 rounded-3xl border border-white/10 bg-slate-950/50 p-5 text-sm">
      <div>
        <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Data Sources</div>
        <div className="mt-2 flex flex-wrap gap-2">
          {sourceViews.length ? sourceViews.map((view) => <span key={view} className="rounded-full border border-white/10 px-2 py-1 font-mono text-xs text-slate-300">{view}</span>) : <span className="text-slate-400">No source metadata</span>}
        </div>
      </div>
      <div>
        <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Warnings</div>
        {warnings.length ? (
          <ul className="mt-2 list-disc pl-5 text-amber-200">
            {warnings.map((w) => <li key={w}>{w}</li>)}
          </ul>
        ) : (
          <div className="mt-2 text-emerald-200">No warnings</div>
        )}
      </div>
    </div>
  );
}
