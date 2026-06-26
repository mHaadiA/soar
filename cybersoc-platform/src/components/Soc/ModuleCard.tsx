export default function ModuleCard({ title, summary }: { title: string; summary: string }) {
  return (
    <div className="rounded-3xl border border-white/10 bg-slate-950/50 p-5">
      <div className="text-lg font-semibold text-white">{title}</div>
      <p className="mt-2 text-sm text-slate-300">{summary}</p>
    </div>
  );
}
