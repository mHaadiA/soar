export default function KpiCard({ label, value, detail, onClick }: { label: string; value: string | number; detail?: string; onClick?: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="group relative w-full rounded-[2rem] border p-6 text-left transition-all hover:scale-[1.02] active:scale-[0.98]"
      style={{ 
        backgroundColor: 'var(--theme-surface)',
        borderColor: 'var(--theme-border)'
      }}
    >
      <div className="absolute inset-0 bg-[var(--theme-primary)] opacity-0 group-hover:opacity-[0.03] rounded-[2rem] transition-opacity" />
      
      <div className="relative z-10">
        <div className="text-[10px] font-black uppercase tracking-[0.3em] mb-2" style={{ color: 'var(--theme-muted)' }}>
          {label}
        </div>
        <div className="text-4xl font-black text-white tracking-tighter">
          {value}
        </div>
        {detail && (
          <div className="mt-3 text-[10px] font-bold uppercase tracking-widest" style={{ color: 'var(--theme-primary)' }}>
            {detail}
          </div>
        )}
      </div>
    </button>
  );
}
