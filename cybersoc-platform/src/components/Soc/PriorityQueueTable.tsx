import StatusPill from './StatusPill';

export default function PriorityQueueTable({
  title,
  rows,
  columns,
  emptyMessage,
  onRowClick
}: {
  title: string;
  rows: Array<Record<string, unknown>>;
  columns?: string[];
  emptyMessage?: string;
  onRowClick?: (row: Record<string, unknown>) => void;
}) {
  const keys = columns?.length ? columns : rows.length ? Object.keys(rows[0]).slice(0, 6) : [];
  return (
    <div 
      className="rounded-[2rem] border p-6 overflow-hidden"
      style={{ 
        backgroundColor: 'var(--theme-surface)',
        borderColor: 'var(--theme-border)'
      }}
    >
      <div className="mb-6 flex items-center justify-between px-2">
        <h3 className="text-xl font-black text-white tracking-tight">{title}</h3>
        <div 
          className="px-3 py-1 rounded-full text-[10px] font-black uppercase tracking-widest"
          style={{ backgroundColor: 'var(--theme-bg)', color: 'var(--theme-primary)' }}
        >
          {rows.length} Units
        </div>
      </div>
      {rows.length === 0 ? (
        <div className="px-2 py-8 rounded-2xl border border-dashed border-white/5 text-center text-xs font-bold uppercase tracking-widest text-slate-600">
          {emptyMessage || 'No active data streams.'}
        </div>
      ) : (
        <div className="overflow-auto custom-scrollbar">
          <table className="w-full text-left">
            <thead>
              <tr className="border-b border-white/5 text-[10px] font-black uppercase tracking-[0.2em]" style={{ color: 'var(--theme-muted)' }}>
                {keys.map((key) => (
                  <th key={key} className="px-4 py-3 font-black">{key.replace(/_/g, ' ')}</th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-white/5">
              {rows.slice(0, 25).map((row, idx) => (
                <tr
                  key={idx}
                  className={`group transition-colors ${onRowClick ? 'cursor-pointer hover:bg-white/[0.02]' : ''}`}
                  onClick={onRowClick ? () => onRowClick(row) : undefined}
                >
                  {keys.map((key) => {
                    const value = row[key];
                    const text = value == null ? '' : String(value);
                    return (
                      <td key={key} className="px-4 py-4 text-xs font-medium text-slate-300">
                        {/(status|severity|state)/i.test(key) ? <StatusPill state={text || 'unknown'} /> : text}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
