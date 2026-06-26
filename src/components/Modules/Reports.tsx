import { FileText, Download, Calendar, Plus, ChevronRight, Sparkles } from 'lucide-react';
import { useState, useEffect, useCallback, type FormEvent } from 'react';
import { api } from '../../services/api';
import FormModal, { Field, TextField, SelectField, CheckboxField } from './FormModal';
import type { GeneratedReport, ReportTemplate, ShellProps } from '../../types';

export default function Reports({ onOpenDrawer, onNavigate }: ShellProps) {
  const [templates, setTemplates] = useState<ReportTemplate[]>([]);
  const [reports, setReports] = useState<GeneratedReport[]>([]);
  const [showCreate, setShowCreate] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const emptyForm = { templateName: '', description: '', reportType: 'security' as ReportTemplate['reportType'], isPublic: true };
  const [form, setForm] = useState(emptyForm);

  const loadData = useCallback(
    () =>
      api.getReports()
        .then(({ templates: t, reports: r }) => { setTemplates(t); setReports(r); })
        .catch(() => { setTemplates([]); setReports([]); }),
    []
  );

  useEffect(() => { void loadData(); }, [loadData]);

  const submitCreate = async (event: FormEvent) => {
    event.preventDefault();
    if (!form.templateName.trim()) {
      setError('Template name is required.');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      await api.createReportTemplate({
        templateName: form.templateName.trim(),
        description: form.description.trim() || undefined,
        reportType: form.reportType,
        isPublic: form.isPublic,
      });
      await loadData();
      setShowCreate(false);
      setForm(emptyForm);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to create template.');
    } finally {
      setSubmitting(false);
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Reports</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Generate security, compliance, and executive reports.</p>
        </div>
        <div className="flex items-center gap-2">
          <button
            className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
            onClick={() => { setError(null); setForm(emptyForm); setShowCreate(true); }}
          >
            <Plus className="h-3.5 w-3.5" /> New Template
          </button>
          <button
            className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
            onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Generate report', summary: 'Open the report generation drawer.', detail: 'Use this flow to stage report output.', module: 'reports' })}
          >
            <Plus className="h-3.5 w-3.5" /> Generate
          </button>
        </div>
      </div>

      {showCreate && (
        <FormModal
          title="New report template"
          description="Create a reusable report template. Report rendering is handled separately."
          submitLabel="Create template"
          submitting={submitting}
          error={error}
          onClose={() => setShowCreate(false)}
          onSubmit={submitCreate}
        >
          <Field label="Template name"><TextField value={form.templateName} onChange={(v) => setForm((f) => ({ ...f, templateName: v }))} placeholder="Monthly security summary" required /></Field>
          <Field label="Description"><TextField value={form.description} onChange={(v) => setForm((f) => ({ ...f, description: v }))} placeholder="Optional description" /></Field>
          <Field label="Report type"><SelectField value={form.reportType} onChange={(v) => setForm((f) => ({ ...f, reportType: v as ReportTemplate['reportType'] }))} options={['security', 'compliance', 'operational', 'executive', 'custom']} /></Field>
          <CheckboxField label="Visible to all users (public)" checked={form.isPublic} onChange={(c) => setForm((f) => ({ ...f, isPublic: c }))} />
        </FormModal>
      )}

      {/* KPI stats */}
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {[
          { label: 'Templates', value: templates.length, icon: FileText },
          { label: 'Generated', value: reports.length, icon: Download },
          { label: 'Scheduled', value: 0, icon: Calendar },
          { label: 'This Month', value: reports.length, icon: Sparkles }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <button
              key={stat.label}
              className={`${card} p-4 text-left transition hover:border-soc-blue/40 hover:bg-soc-container-high`}
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: 'Report details.', detail: 'Open report details.', module: 'reports' })}
            >
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className="h-4 w-4 text-soc-blue" />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
              <div className="mt-1 flex items-center gap-1 text-[11px] font-semibold text-soc-border-light">
                Open <ChevronRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      {/* Templates + Generated */}
      <div className="grid gap-4 xl:grid-cols-[1fr_0.9fr]">
        {/* Templates */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div>
              <div className="text-sm font-semibold text-soc-text">Report Templates</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Create or inspect a template before generation</div>
            </div>
            <button
              className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
              onClick={() => onNavigate?.('executive')}
            >Executive</button>
          </div>
          {templates.length === 0 ? (
            <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-6 text-sm text-soc-border-light">
              No report templates yet.
            </div>
          ) : (
            <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
              {templates.map((t) => (
                <button
                  key={t.id}
                  className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={() => onOpenDrawer?.({ kind: 'approval', title: t.templateName, summary: 'Open the report template drawer.', detail: t.reportType, module: 'reports' })}
                >
                  <div className="flex items-center gap-2 mb-2">
                    <FileText className="h-4 w-4 shrink-0 text-soc-blue" />
                    <span className="truncate text-sm font-medium text-soc-text">{t.templateName}</span>
                  </div>
                  <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-1.5 py-0.5 text-[10px] font-semibold text-soc-blue">{t.reportType}</span>
                </button>
              ))}
            </div>
          )}
        </div>

        <div className="space-y-4">
          {/* Generated reports */}
          <div className={`${card} p-4`}>
            <div className="mb-3 flex items-center justify-between">
              <div>
                <div className="text-sm font-semibold text-soc-text">Generated Reports</div>
                <div className="mt-0.5 text-xs text-soc-text-dim">Recent outputs ready for review</div>
              </div>
              <Download className="h-4 w-4 text-soc-text-dim" />
            </div>
            {reports.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
                No generated reports yet.
              </div>
            ) : (
              <div className="space-y-1.5">
                {reports.map((r) => (
                  <button
                    key={r.id}
                    className="flex h-12 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                    onClick={() => onOpenDrawer?.({ kind: 'packet', title: r.reportName, summary: 'Open the report packet.', detail: `Format: ${r.fileFormat}`, module: 'reports' })}
                  >
                    <div className="min-w-0">
                      <div className="truncate text-sm font-medium text-soc-text">{r.reportName}</div>
                      <div className="font-soc-mono text-[10px] text-soc-border-light">{new Date(r.generatedAt).toLocaleString()}</div>
                    </div>
                    <span className="ml-3 shrink-0 rounded border border-soc-border bg-soc-container px-2 py-0.5 text-[10px] font-semibold uppercase text-soc-text-dim">{r.fileFormat}</span>
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Quick actions */}
          <div className={`${card} p-4`}>
            <div className="mb-3 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Quick Actions</div>
              <Plus className="h-4 w-4 text-soc-text-dim" />
            </div>
            <div className="space-y-1.5">
              {[
                { label: 'Generate report', action: () => onOpenDrawer?.({ kind: 'approval', title: 'Generate report', summary: 'Open the report generation drawer.', module: 'reports' }) },
                { label: 'Open settings', action: () => onNavigate?.('settings') },
                { label: 'Open compliance', action: () => onNavigate?.('compliance') }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex h-10 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={item.action}
                >
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
