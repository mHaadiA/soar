import { FileText, Download, Calendar, Plus, ArrowRight, Sparkles } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { GeneratedReport, ReportTemplate, ShellProps } from '../../types';

export default function Reports({ onOpenDrawer, onNavigate }: ShellProps) {
  const [templates, setTemplates] = useState<ReportTemplate[]>([]);
  const [reports, setReports] = useState<GeneratedReport[]>([]);

  useEffect(() => {
    void api.getReports()
      .then(({ templates: loadedTemplates, reports: loadedReports }) => {
        setTemplates(loadedTemplates);
        setReports(loadedReports);
      })
      .catch(() => {
        setTemplates([]);
        setReports([]);
      });
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Narrative Engine</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Reports</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Generate security, compliance, and executive reports with premium drill-down surfaces.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Generate report',
                summary: 'Open the report generation drawer.',
                detail: 'Use this flow to stage report output without pretending it has persisted.',
                module: 'reports'
              })
            }
          >
            Generate Report
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Board-ready exports</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Templates', value: templates.length, icon: FileText, detail: 'Open report templates.' },
          { label: 'Generated', value: reports.length, icon: Download, detail: 'Review generated reports.' },
          { label: 'Scheduled', value: 0, icon: Calendar, detail: 'Open scheduling details.' },
          { label: 'This Month', value: reports.length, icon: Sparkles, detail: 'Inspect monthly output.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: stat.detail, detail: 'Open report details.', module: 'reports' })}
            >
              <Icon className="mb-4 h-8 w-8 text-cyan-300" />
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

      <div className="grid gap-6 xl:grid-cols-[1fr_0.9fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Report Templates</h3>
              <p className="mt-1 text-sm text-slate-400">Create or inspect a template before generation.</p>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('executive')}>
              Open executive
            </button>
          </div>
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
            {templates.length ? templates.map((template) => (
              <button
                key={template.id}
                className="rounded-[1.5rem] border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: template.templateName, summary: 'Open the report template drawer.', detail: template.reportType, module: 'reports' })}
              >
                <div className="mb-3 flex items-center gap-3">
                  <FileText className="h-8 w-8 text-cyan-300" />
                  <div>
                    <h4 className="font-medium text-white">{template.templateName}</h4>
                    <span className="rounded-full bg-cyan-400/10 px-2 py-1 text-xs font-medium text-cyan-200">{template.reportType}</span>
                  </div>
                </div>
                <div className="text-sm text-slate-400">Open and generate a report from this template.</div>
              </button>
            )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No report templates yet.</div>}
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Generated Reports</h3>
                <p className="mt-1 text-sm text-slate-400">Recent outputs with download and inspection actions.</p>
              </div>
              <Download className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {reports.length ? reports.map((report) => (
                <button
                  key={report.id}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() => onOpenDrawer?.({ kind: 'packet', title: report.reportName, summary: 'Open the report packet.', detail: `Format: ${report.fileFormat}`, module: 'reports' })}
                >
                  <div>
                    <div className="font-medium text-white">{report.reportName}</div>
                    <div className="mt-1 text-sm text-slate-400">{new Date(report.generatedAt).toLocaleString()}</div>
                  </div>
                  <span className="rounded-full bg-white/5 px-3 py-1 text-xs font-medium uppercase text-slate-300">{report.fileFormat}</span>
                </button>
              )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No generated reports yet.</div>}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Quick Actions</h3>
                <p className="mt-1 text-sm text-slate-400">Common reporting workflow paths.</p>
              </div>
              <Plus className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Generate report', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Generate report', summary: 'Open the report generation drawer.', module: 'reports' }) },
                { label: 'Open settings', action: () => onNavigate?.('settings') },
                { label: 'Open compliance', action: () => onNavigate?.('compliance') }
              ].map((item) => (
                <button key={item.label} className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={item.action}>
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">Open module</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
