import type { ReactNode } from 'react';

export default function WorkspaceShell({ title, subtitle, children }: { title: string; subtitle: string; children: ReactNode }) {
  return (
    <section className="space-y-5 p-4 sm:p-6 lg:p-8">
      <div 
        className="rounded-[2.5rem] border border-white/10 p-8 shadow-2xl backdrop-blur-xl relative overflow-hidden"
        style={{ 
          backgroundColor: 'var(--theme-surface)',
          borderColor: 'var(--theme-border)'
        }}
      >
        <div className="absolute top-0 right-0 w-96 h-96 bg-[var(--theme-primary)] opacity-5 blur-[100px] -mr-48 -mt-48" />
        
        <div className="relative z-10">
          <div className="text-[10px] font-black uppercase tracking-[0.4em] mb-3" style={{ color: 'var(--theme-primary)' }}>
            CyberSOC Systems Protocol
          </div>
          <h2 className="text-4xl font-black text-white tracking-tighter sm:text-5xl">{title}</h2>
          <p className="mt-4 max-w-2xl text-sm font-medium leading-relaxed" style={{ color: 'var(--theme-muted)' }}>
            {subtitle}
          </p>
        </div>
      </div>
      <div className="space-y-6">
        {children}
      </div>
    </section>
  );
}
