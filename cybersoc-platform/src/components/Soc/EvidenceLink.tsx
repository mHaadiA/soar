export default function EvidenceLink({ path, modifiedAt }: { path: string; modifiedAt?: string }) {
  return (
    <div className="rounded-2xl border border-white/10 bg-slate-950/50 px-3 py-2 text-sm">
      <div className="font-mono text-cyan-200">{path}</div>
      {modifiedAt ? <div className="text-xs text-slate-400">Updated {new Date(modifiedAt).toLocaleString()}</div> : null}
    </div>
  );
}
