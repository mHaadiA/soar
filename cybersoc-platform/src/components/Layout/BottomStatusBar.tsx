import { Clock, Database, Radio, Zap } from 'lucide-react';

interface BottomStatusBarProps {
  freshness: string;
  latency: number;
  pollingMode: string;
  apiState: string;
}

export default function BottomStatusBar({ freshness, latency, pollingMode, apiState }: BottomStatusBarProps) {
  const apiTone = apiState === 'degraded' ? 'text-amber-300' : apiState === 'not_configured' ? 'text-slate-400' : 'text-emerald-500';

  return (
    <footer className="h-8 border-t border-white/5 bg-slate-950 px-4 flex items-center justify-between text-[10px] font-bold uppercase tracking-widest text-slate-500">
      <div className="flex items-center gap-6">
        <div className="flex items-center gap-2">
          <Clock className="h-3 w-3" />
          <span>Data Freshness: <span className="text-cyan-400">{freshness}</span></span>
        </div>
        <div className="flex items-center gap-2">
          <Zap className="h-3 w-3" />
          <span>API Latency: <span className="text-emerald-400">{latency}ms</span></span>
        </div>
        <div className="flex items-center gap-2">
          <Radio className="h-3 w-3" />
          <span>Sync Mode: <span className="text-blue-400">{pollingMode}</span></span>
        </div>
      </div>
      
      <div className="flex items-center gap-6">
        <div className="flex items-center gap-2">
          <Database className="h-3 w-3" />
          <span>Backend: <span className={apiTone}>{apiState}</span></span>
        </div>
        <div className="flex items-center gap-4 text-slate-600">
          <span>[J/K] Navigate</span>
          <span>[/] Search</span>
          <span>[?] Shortcuts</span>
        </div>
      </div>
    </footer>
  );
}
