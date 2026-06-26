import {
  Activity,
  AlertTriangle,
  Bug,
  ChevronLeft,
  ChevronRight,
  Clock,
  Database,
  Download,
  Eye,
  FileCheck,
  Filter,
  Gauge,
  Layers,
  Link2,
  ListChecks,
  PlayCircle,
  Radar,
  RefreshCw,
  Search,
  Server,
  ShieldAlert,
  ShieldCheck,
  SlidersHorizontal,
  X
} from 'lucide-react';
import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react';
import { api } from '../../services/api';
import FormModal, { Field, TextField, SelectField, CheckboxField } from './FormModal';
import type { ComplianceControl, ComplianceFramework, GrcDashboard, JsonObject, JsonValue, ShellProps } from '../../types';

type Row = Record<string, unknown>;
type SortKey = 'control_id' | 'title' | 'status' | 'score' | 'evidence_count' | 'findings_count' | 'last_assessed';

const emptyDashboard: GrcDashboard = {
  success: false,
  metadata: { source: 'degraded', warnings: ['Backend unavailable'], degraded: true },
  summary: {},
  frameworks: [],
  controls: [],
  evidence: [],
  findings: [],
  remediation: [],
  risk_register: [],
  reports: [],
  wazuh: {}
};

function row(value: unknown): Row {
  return value && typeof value === 'object' && !Array.isArray(value) ? (value as Row) : {};
}

function rows(value: unknown): Row[] {
  return Array.isArray(value) ? (value.filter((item) => item && typeof item === 'object') as Row[]) : [];
}

function text(source: Row | JsonObject, key: string, fallback = ''): string {
  const value = (source as Row)[key];
  if (value === null || value === undefined || value === '') return fallback;
  return String(value);
}

function num(source: Row | JsonObject, key: string): number | null {
  const value = (source as Row)[key];
  if (value === null || value === undefined || value === '') return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}


function formatMetric(value: number | null, suffix = ''): string {
  return value === null ? 'Not assessed' : `${value.toLocaleString()}${suffix}`;
}

function formatDate(value: unknown): string {
  if (!value) return 'Not assessed';
  const date = new Date(String(value));
  return Number.isNaN(date.getTime()) ? 'Not assessed' : date.toLocaleString();
}

function statusTone(status: string): string {
  const normalized = status.toLowerCase();
  if (['passed', 'strong', 'current', 'pass', 'live'].includes(normalized)) return 'border-emerald-400/30 bg-emerald-400/10 text-emerald-300';
  if (['failed', 'at risk', 'non_compliant', 'critical', 'high'].includes(normalized)) return 'border-rose-400/30 bg-rose-400/10 text-rose-300';
  if (['partial', 'needs attention', 'stale', 'medium', 'degraded'].includes(normalized)) return 'border-amber-300/30 bg-amber-300/10 text-amber-200';
  return 'border-soc-border bg-soc-surface text-soc-border-light';
}

function severityTone(severity: string): string {
  const normalized = severity.toLowerCase();
  if (normalized === 'critical') return 'bg-rose-500';
  if (normalized === 'high') return 'bg-orange-400';
  if (normalized === 'medium') return 'bg-amber-300';
  if (normalized === 'low') return 'bg-cyan-300';
  return 'bg-soc-border-light';
}

function sourceLabel(value: string): string {
  if (!value) return 'grc-engine';
  return value.replaceAll('_', '-');
}

function downloadFile(filename: string, content: string, type: string) {
  const blob = new Blob([content], { type });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.click();
  URL.revokeObjectURL(url);
}

function csvValue(value: unknown): string {
  const raw = value === null || value === undefined ? '' : String(value);
  return `"${raw.replaceAll('"', '""')}"`;
}

function Ring({ value, label, sublabel, accent }: { value: number | null; label: string; sublabel: string; accent: string }) {
  const safeValue = value === null ? 0 : Math.max(0, Math.min(100, value));
  return (
    <div className="flex items-center gap-4">
      <div className="relative grid h-28 w-28 shrink-0 place-items-center rounded-full border border-white/10 bg-soc-surface shadow-[0_0_45px_rgba(45,212,191,0.12)]"
        style={{ background: `conic-gradient(${accent} ${safeValue * 3.6}deg, rgba(31,41,55,0.9) 0deg)` }}>
        <div className="grid h-20 w-20 place-items-center rounded-full border border-soc-border bg-soc-base/95">
          <div className="text-center">
            <div className="text-2xl font-semibold text-soc-text">{value === null ? 'NA' : value}</div>
            <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{value === null ? '' : '%'}</div>
          </div>
        </div>
      </div>
      <div className="min-w-0">
        <div className="text-sm font-semibold text-soc-text">{label}</div>
        <div className="mt-1 text-xs leading-5 text-soc-text-dim">{sublabel}</div>
      </div>
    </div>
  );
}

function EmptyState({ title, detail }: { title: string; detail: string }) {
  return (
    <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface/70 p-5 text-sm text-soc-border-light">
      <div className="font-semibold text-soc-text">{title}</div>
      <div className="mt-1 leading-5">{detail}</div>
    </div>
  );
}

export default function ComplianceCenter({ onOpenDrawer }: ShellProps) {
  const [dashboard, setDashboard] = useState<GrcDashboard>(emptyDashboard);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [assessing, setAssessing] = useState(false);
  const [query, setQuery] = useState('');
  const [frameworkFilter, setFrameworkFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const [sourceFilter, setSourceFilter] = useState('all');
  const [severityFilter, setSeverityFilter] = useState('all');
  const [sortKey, setSortKey] = useState<SortKey>('control_id');
  const [sortDirection, setSortDirection] = useState<'asc' | 'desc'>('asc');
  const [page, setPage] = useState(1);
  const [selectedControlId, setSelectedControlId] = useState<string>('');
  const [message, setMessage] = useState('');
  const [showFramework, setShowFramework] = useState(false);
  const [showControl, setShowControl] = useState(false);
  const [creating, setCreating] = useState(false);
  const [createError, setCreateError] = useState<string | null>(null);
  const emptyFramework = { frameworkName: '', frameworkCode: '', authority: '', version: '', category: 'industry' as NonNullable<ComplianceFramework['category']> };
  const [fwForm, setFwForm] = useState(emptyFramework);
  const emptyControl = { frameworkId: '', controlId: '', controlName: '', description: '', verificationType: 'manual' as NonNullable<ComplianceControl['verificationType']>, required: true, automated: false };
  const [ctlForm, setCtlForm] = useState(emptyControl);

  const loadGrc = useCallback(async () => {
    setRefreshing(true);
    try {
      const payload = await api.getGrcDashboard();
      setDashboard(payload);
      const firstControl = rows(payload.controls)[0];
      if (firstControl) setSelectedControlId((current) => current || text(firstControl, 'control_id'));
    } catch (error) {
      setDashboard({
        ...emptyDashboard,
        metadata: { source: 'degraded', warnings: [error instanceof Error ? error.message : 'Backend unavailable'], degraded: true }
      });
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, []);

  useEffect(() => { void loadGrc(); }, [loadGrc]);

  const submitFramework = async (event: FormEvent) => {
    event.preventDefault();
    if (!fwForm.frameworkName.trim() || !fwForm.frameworkCode.trim()) {
      setCreateError('Framework name and code are required.');
      return;
    }
    setCreating(true);
    setCreateError(null);
    try {
      await api.createComplianceFramework({
        frameworkName: fwForm.frameworkName.trim(),
        frameworkCode: fwForm.frameworkCode.trim(),
        authority: fwForm.authority.trim() || undefined,
        version: fwForm.version.trim() || undefined,
        category: fwForm.category,
      });
      await loadGrc();
      setShowFramework(false);
      setFwForm(emptyFramework);
    } catch (err) {
      setCreateError(err instanceof Error ? err.message : 'Failed to create framework.');
    } finally {
      setCreating(false);
    }
  };

  const submitControl = async (event: FormEvent) => {
    event.preventDefault();
    if (!ctlForm.frameworkId.trim() || !ctlForm.controlId.trim() || !ctlForm.controlName.trim()) {
      setCreateError('Framework, control ID and control name are required.');
      return;
    }
    setCreating(true);
    setCreateError(null);
    try {
      await api.createComplianceControl({
        frameworkId: ctlForm.frameworkId.trim(),
        controlId: ctlForm.controlId.trim(),
        controlName: ctlForm.controlName.trim(),
        description: ctlForm.description.trim() || undefined,
        verificationType: ctlForm.verificationType,
        required: ctlForm.required,
        automated: ctlForm.automated,
      });
      await loadGrc();
      setShowControl(false);
      setCtlForm(emptyControl);
    } catch (err) {
      setCreateError(err instanceof Error ? err.message : 'Failed to create control.');
    } finally {
      setCreating(false);
    }
  };

  const summary = dashboard.summary;
  const metadata = dashboard.metadata;
  const controls = useMemo(() => rows(dashboard.controls), [dashboard.controls]);
  const frameworks = useMemo(() => rows(dashboard.frameworks), [dashboard.frameworks]);
  const evidence = useMemo(() => rows(dashboard.evidence), [dashboard.evidence]);
  const findings = useMemo(() => rows(dashboard.findings), [dashboard.findings]);
  const remediation = useMemo(() => rows(dashboard.remediation), [dashboard.remediation]);
  const risks = useMemo(() => rows(dashboard.risk_register), [dashboard.risk_register]);
  const wazuh = row(dashboard.wazuh);
  const audit = row(summary.audit_readiness);
  const wazuhDiagnostics = row(wazuh.diagnostics);

  const selectedControl = useMemo(() => controls.find((control) => text(control, 'control_id') === selectedControlId) || controls[0], [controls, selectedControlId]);
  const selectedEvidence = useMemo(() => evidence.filter((item) => text(item, 'control_id') === text(selectedControl || {}, 'control_id')), [evidence, selectedControl]);
  const selectedFindings = useMemo(() => findings.filter((item) => text(item, 'control_id') === text(selectedControl || {}, 'control_id')), [findings, selectedControl]);
  const selectedRemediation = useMemo(() => remediation.filter((item) => text(item, 'affected_control') === text(selectedControl || {}, 'control_id')), [remediation, selectedControl]);

  const frameworkOptions = useMemo(() => ['all', ...new Set(controls.map((control) => text(control, 'framework_id')).filter(Boolean))], [controls]);
  const statusOptions = useMemo(() => ['all', ...new Set(controls.map((control) => text(control, 'status')).filter(Boolean))], [controls]);
  const sourceOptions = useMemo(() => ['all', ...new Set(evidence.map((item) => sourceLabel(text(item, 'source') || text(item, 'source_type'))).filter(Boolean))], [evidence]);

  const filteredControls = useMemo(() => {
    const q = query.trim().toLowerCase();
    const sourceControls = new Set(
      evidence
        .filter((item) => sourceFilter === 'all' || sourceLabel(text(item, 'source') || text(item, 'source_type')) === sourceFilter)
        .map((item) => text(item, 'control_id'))
    );
    const severityControls = new Set(
      findings
        .filter((item) => severityFilter === 'all' || text(item, 'severity').toLowerCase() === severityFilter)
        .map((item) => text(item, 'control_id'))
    );

    return controls
      .filter((control) => frameworkFilter === 'all' || text(control, 'framework_id') === frameworkFilter)
      .filter((control) => statusFilter === 'all' || text(control, 'status') === statusFilter)
      .filter((control) => sourceFilter === 'all' || sourceControls.has(text(control, 'control_id')))
      .filter((control) => severityFilter === 'all' || severityControls.has(text(control, 'control_id')))
      .filter((control) => {
        if (!q) return true;
        return [text(control, 'control_id'), text(control, 'title'), text(control, 'control_name'), text(control, 'objective'), text(control, 'owner')]
          .join(' ')
          .toLowerCase()
          .includes(q);
      })
      .sort((a, b) => {
        const av = sortKey === 'score' || sortKey === 'evidence_count' || sortKey === 'findings_count' ? num(a, sortKey) ?? -1 : text(a, sortKey);
        const bv = sortKey === 'score' || sortKey === 'evidence_count' || sortKey === 'findings_count' ? num(b, sortKey) ?? -1 : text(b, sortKey);
        const result = av > bv ? 1 : av < bv ? -1 : 0;
        return sortDirection === 'asc' ? result : -result;
      });
  }, [controls, evidence, findings, frameworkFilter, query, severityFilter, sortDirection, sortKey, sourceFilter, statusFilter]);

  const pageSize = 8;
  const pageCount = Math.max(1, Math.ceil(filteredControls.length / pageSize));
  const currentPage = Math.min(page, pageCount);
  const visibleControls = filteredControls.slice((currentPage - 1) * pageSize, currentPage * pageSize);

  const sourceMix = useMemo(() => {
    const groups = new Map<string, number>();
    evidence.forEach((item) => {
      const key = sourceLabel(text(item, 'source') || text(item, 'source_type'));
      groups.set(key, (groups.get(key) || 0) + 1);
    });
    return [...groups.entries()].map(([label, count]) => ({ label, count }));
  }, [evidence]);

  const findingSeverity = useMemo(() => {
    const levels = ['critical', 'high', 'medium', 'low'];
    return levels.map((level) => ({ level, count: findings.filter((item) => text(item, 'severity').toLowerCase() === level).length }));
  }, [findings]);

  const runAssessment = async (controlId?: string) => {
    setAssessing(true);
    setMessage('');
    try {
      const result = await api.runGrcAssessment(controlId);
      setMessage(text(result as Row, 'message', 'Assessment completed.'));
      await loadGrc();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : 'Assessment failed.');
    } finally {
      setAssessing(false);
    }
  };

  const exportControls = (format: 'csv' | 'json') => {
    if (format === 'json') {
      downloadFile('grc-controls.json', JSON.stringify(filteredControls, null, 2), 'application/json');
      return;
    }
    const headers = ['control_id', 'title', 'framework_id', 'owner', 'status', 'score', 'evidence_count', 'wazuh_evidence_count', 'findings_count', 'last_assessed', 'freshness'];
    const csv = [headers.join(','), ...filteredControls.map((control) => headers.map((header) => csvValue(control[header])).join(','))].join('\n');
    downloadFile('grc-controls.csv', csv, 'text/csv');
  };

  const setSort = (key: SortKey) => {
    if (sortKey === key) {
      setSortDirection(sortDirection === 'asc' ? 'desc' : 'asc');
    } else {
      setSortKey(key);
      setSortDirection('asc');
    }
  };

  const kpis = [
    { label: 'Frameworks', value: formatMetric(num(summary, 'frameworks')), icon: FileCheck, tone: 'text-cyan-300' },
    { label: 'Controls', value: formatMetric(num(summary, 'controls')), icon: ListChecks, tone: 'text-emerald-300' },
    { label: 'Evidence Records', value: formatMetric(num(summary, 'evidence_records')), icon: Database, tone: 'text-sky-300' },
    { label: 'Evidence Coverage', value: formatMetric(num(summary, 'evidence_coverage'), '%'), icon: Gauge, tone: 'text-teal-300' },
    { label: 'Current Evidence', value: formatMetric(num(summary, 'current_evidence')), icon: Clock, tone: 'text-emerald-300' },
    { label: 'Stale Evidence', value: formatMetric(num(summary, 'stale_evidence')), icon: AlertTriangle, tone: 'text-amber-200' },
    { label: 'Open Findings', value: formatMetric(num(summary, 'open_findings')), icon: ShieldAlert, tone: 'text-rose-300' },
    { label: 'Critical/High Findings', value: formatMetric(num(summary, 'critical_high_findings')), icon: AlertTriangle, tone: 'text-orange-300' },
    { label: 'Active Risks', value: formatMetric(num(summary, 'active_risks')), icon: Radar, tone: 'text-fuchsia-200' },
    { label: 'Overdue Remediation', value: formatMetric(num(summary, 'overdue_remediation')), icon: Clock, tone: 'text-rose-300' },
    { label: 'Wazuh Agents Monitored', value: formatMetric(num(summary, 'wazuh_agents_monitored')), icon: Server, tone: 'text-cyan-300' },
    { label: 'SCA Failed Checks', value: formatMetric(num(summary, 'sca_failed_checks')), icon: ShieldCheck, tone: 'text-amber-200' },
    { label: 'Critical Vulnerabilities', value: formatMetric(num(summary, 'critical_vulnerabilities')), icon: Bug, tone: 'text-rose-300' }
  ];

  const loadingSkeleton = loading ? (
    <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
      {Array.from({ length: 8 }).map((_, index) => <div key={index} className="h-28 animate-pulse rounded-lg border border-soc-border bg-soc-container" />)}
    </div>
  ) : null;

  return (
    <div className="min-w-0 space-y-5 overflow-hidden pb-8">
      {showFramework && (
        <FormModal
          title="Add compliance framework"
          description="Register a new framework that controls can be mapped to."
          submitLabel="Create framework"
          submitting={creating}
          error={createError}
          onClose={() => setShowFramework(false)}
          onSubmit={submitFramework}
        >
          <Field label="Framework name"><TextField value={fwForm.frameworkName} onChange={(v) => setFwForm((f) => ({ ...f, frameworkName: v }))} placeholder="NIST CSF 2.0" required /></Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Framework code"><TextField value={fwForm.frameworkCode} onChange={(v) => setFwForm((f) => ({ ...f, frameworkCode: v }))} placeholder="nist-csf" required /></Field>
            <Field label="Category"><SelectField value={fwForm.category} onChange={(v) => setFwForm((f) => ({ ...f, category: v as NonNullable<ComplianceFramework['category']> }))} options={['regulatory', 'industry', 'internal']} /></Field>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Authority"><TextField value={fwForm.authority} onChange={(v) => setFwForm((f) => ({ ...f, authority: v }))} placeholder="NIST" /></Field>
            <Field label="Version"><TextField value={fwForm.version} onChange={(v) => setFwForm((f) => ({ ...f, version: v }))} placeholder="2.0" /></Field>
          </div>
        </FormModal>
      )}

      {showControl && (
        <FormModal
          title="Add control"
          description="Add a control under an existing framework."
          submitLabel="Create control"
          submitting={creating}
          error={createError}
          onClose={() => setShowControl(false)}
          onSubmit={submitControl}
        >
          <Field label="Framework">
            <SelectField
              value={ctlForm.frameworkId}
              onChange={(v) => setCtlForm((f) => ({ ...f, frameworkId: v }))}
              options={frameworks.map((fw) => ({ value: text(fw, 'id'), label: text(fw, 'framework_name') || text(fw, 'framework_code') || text(fw, 'id') })).filter((o) => o.value)}
            />
          </Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Control ID"><TextField value={ctlForm.controlId} onChange={(v) => setCtlForm((f) => ({ ...f, controlId: v }))} placeholder="AC-2" required /></Field>
            <Field label="Verification"><SelectField value={ctlForm.verificationType} onChange={(v) => setCtlForm((f) => ({ ...f, verificationType: v as NonNullable<ComplianceControl['verificationType']> }))} options={['asset_inventory', 'vulnerability_management', 'integration_health', 'syslog_ingestion', 'incident_response', 'manual']} /></Field>
          </div>
          <Field label="Control name"><TextField value={ctlForm.controlName} onChange={(v) => setCtlForm((f) => ({ ...f, controlName: v }))} placeholder="Account management" required /></Field>
          <Field label="Description"><TextField value={ctlForm.description} onChange={(v) => setCtlForm((f) => ({ ...f, description: v }))} placeholder="Optional" /></Field>
          <div className="flex items-center gap-5">
            <CheckboxField label="Required" checked={ctlForm.required} onChange={(c) => setCtlForm((f) => ({ ...f, required: c }))} />
            <CheckboxField label="Automated" checked={ctlForm.automated} onChange={(c) => setCtlForm((f) => ({ ...f, automated: c }))} />
          </div>
        </FormModal>
      )}

      <section className="relative overflow-hidden rounded-lg border border-white/10 bg-[radial-gradient(circle_at_top_left,rgba(34,211,238,0.18),transparent_36%),linear-gradient(135deg,rgba(15,23,42,0.98),rgba(12,18,28,0.94))] p-5 shadow-[0_0_60px_rgba(45,212,191,0.08)]">
        <div className="absolute inset-x-0 top-0 h-px bg-gradient-to-r from-cyan-300/60 via-emerald-300/60 to-transparent" />
        <div className="flex flex-col gap-5 xl:flex-row xl:items-center xl:justify-between">
          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-2">
              <h2 className="text-2xl font-semibold tracking-normal text-soc-text">GRC Command Center</h2>
              <span className={`rounded border px-2 py-1 text-[10px] font-semibold uppercase tracking-widest ${metadata.degraded ? statusTone('degraded') : statusTone('live')}`}>
                {metadata.degraded ? 'Degraded' : 'Live'}
              </span>
              <span className={`rounded border px-2 py-1 text-[10px] font-semibold uppercase tracking-widest ${row(wazuhDiagnostics).degraded ? statusTone('degraded') : statusTone(num(summary, 'wazuh_agents_monitored') ? 'live' : 'not assessed')}`}>
                Wazuh {num(summary, 'wazuh_agents_monitored') ? 'connected' : metadata.degraded ? 'unavailable' : 'not assessed'}
              </span>
            </div>
            <p className="mt-2 max-w-3xl text-sm leading-6 text-soc-text-dim">Evidence-backed governance, risk, compliance and audit readiness</p>
            <div className="mt-3 flex flex-wrap items-center gap-3 text-xs text-soc-border-light">
              <span className="inline-flex items-center gap-1.5"><Clock className="h-3.5 w-3.5" />Last evidence refresh: {formatDate(summary.last_evidence_refresh || metadata.last_collected_at)}</span>
              <span className="inline-flex items-center gap-1.5"><Database className="h-3.5 w-3.5" />Source: {sourceLabel(metadata.source)}</span>
            </div>
          </div>
          <div className="grid gap-4 md:grid-cols-2 xl:w-[560px]">
            <Ring value={num(summary, 'posture_score')} label="Overall Compliance Posture" sublabel="Evidence-backed controls only" accent="#22d3ee" />
            <Ring value={num(audit, 'score')} label={`Audit Readiness ${text(audit, 'grade', 'Not assessed')}`} sublabel="Operational readiness, not certification" accent="#34d399" />
          </div>
        </div>
        {metadata.warnings.length > 0 && (
          <div className="mt-4 rounded-lg border border-amber-300/25 bg-amber-300/10 p-3 text-sm text-amber-100">
            <div className="font-semibold">Degraded diagnostics</div>
            <div className="mt-1 text-xs leading-5">{metadata.warnings.slice(0, 3).join(' | ')}</div>
          </div>
        )}
      </section>

      {loadingSkeleton}

      {!loading && (
        <>
          <section className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4 2xl:grid-cols-5">
            {kpis.map((kpi) => {
              const Icon = kpi.icon;
              return (
                <div key={kpi.label} className="rounded-lg border border-white/10 bg-soc-container/90 p-4 shadow-[inset_0_1px_0_rgba(255,255,255,0.04)]">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0 text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{kpi.label}</div>
                    <Icon className={`h-4 w-4 shrink-0 ${kpi.tone}`} />
                  </div>
                  <div className="mt-3 break-words text-2xl font-semibold text-soc-text">{kpi.value}</div>
                </div>
              );
            })}
          </section>

          <section className="grid gap-4 xl:grid-cols-5">
            {frameworks.map((framework) => {
              const score = num(framework, 'score');
              return (
                <button key={text(framework, 'id') || text(framework, 'framework_code')} onClick={() => { setFrameworkFilter(text(framework, 'id')); setPage(1); }}
                  className={`rounded-lg border p-4 text-left transition hover:border-cyan-300/50 ${frameworkFilter === text(framework, 'id') ? 'border-cyan-300/50 bg-cyan-300/10' : 'border-white/10 bg-soc-container/80'}`}>
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <div className="text-sm font-semibold text-soc-text">{text(framework, 'framework_name')}</div>
                      <div className="mt-1 text-[10px] uppercase tracking-widest text-soc-border-light">{text(framework, 'version') || text(framework, 'authority')}</div>
                    </div>
                    <span className={`shrink-0 rounded border px-2 py-0.5 text-[10px] font-semibold ${statusTone(text(framework, 'status'))}`}>{text(framework, 'status', 'Not assessed')}</span>
                  </div>
                  <div className="mt-4 flex items-center gap-3">
                    <div className="h-2 flex-1 overflow-hidden rounded-full bg-soc-border/40">
                      <div className="h-full rounded-full bg-gradient-to-r from-cyan-300 to-emerald-300" style={{ width: `${score ?? 0}%` }} />
                    </div>
                    <span className="font-soc-mono text-xs font-semibold text-soc-text">{formatMetric(score, '%')}</span>
                  </div>
                  <div className="mt-3 grid grid-cols-4 gap-1 text-center text-[10px] text-soc-text-dim">
                    <span>{num(framework, 'controls_passed') ?? 0} pass</span>
                    <span>{num(framework, 'controls_partial') ?? 0} partial</span>
                    <span>{num(framework, 'controls_failed') ?? 0} fail</span>
                    <span>{num(framework, 'controls_not_assessed') ?? 0} NA</span>
                  </div>
                  <div className="mt-3 text-xs leading-5 text-soc-border-light">Coverage: {formatMetric(num(framework, 'evidence_coverage'), '%')}</div>
                  <div className="mt-1 line-clamp-2 text-xs leading-5 text-soc-text-dim">{text(framework, 'top_gap_reason', 'Not assessed')}</div>
                </button>
              );
            })}
          </section>

          <section className="grid gap-4 xl:grid-cols-[minmax(0,1.45fr)_minmax(360px,0.55fr)]">
            <div className="min-w-0 rounded-lg border border-white/10 bg-soc-container/90">
              <div className="sticky top-0 z-10 border-b border-soc-border bg-soc-container/95 p-4 backdrop-blur">
                <div className="flex flex-col gap-3 xl:flex-row xl:items-center xl:justify-between">
                  <div>
                    <div className="text-sm font-semibold text-soc-text">Control Assurance Matrix</div>
                    <div className="mt-1 text-xs text-soc-text-dim">Search, filter, sort, export and inspect evidence lineage.</div>
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text hover:border-cyan-300/50" onClick={() => { setCreateError(null); setFwForm(emptyFramework); setShowFramework(true); }}><FileCheck className="h-3.5 w-3.5" />Add framework</button>
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text hover:border-cyan-300/50" onClick={() => { setCreateError(null); setCtlForm({ ...emptyControl, frameworkId: text(frameworks[0] || {}, 'id') }); setShowControl(true); }}><ListChecks className="h-3.5 w-3.5" />Add control</button>
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text hover:border-cyan-300/50" onClick={() => exportControls('csv')}><Download className="h-3.5 w-3.5" />CSV</button>
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text hover:border-cyan-300/50" onClick={() => exportControls('json')}><Download className="h-3.5 w-3.5" />JSON</button>
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg bg-cyan-300 px-3 text-xs font-semibold text-soc-base disabled:opacity-60" disabled={assessing} onClick={() => void runAssessment()}><PlayCircle className="h-3.5 w-3.5" />{assessing ? 'Assessing' : 'Run assessment'}</button>
                    <button className="inline-flex h-9 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text hover:border-cyan-300/50" disabled={refreshing} onClick={() => void loadGrc()}><RefreshCw className={`h-3.5 w-3.5 ${refreshing ? 'animate-spin' : ''}`} />Refresh</button>
                  </div>
                </div>
                <div className="mt-4 grid gap-2 md:grid-cols-2 xl:grid-cols-5">
                  <label className="flex h-10 min-w-0 items-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs text-soc-text-dim">
                    <Search className="h-3.5 w-3.5 shrink-0" />
                    <input aria-label="Search controls" value={query} onChange={(event) => { setQuery(event.target.value); setPage(1); }} className="min-w-0 flex-1 bg-transparent text-soc-text outline-none" />
                  </label>
                  <select aria-label="Framework filter" value={frameworkFilter} onChange={(event) => { setFrameworkFilter(event.target.value); setPage(1); }} className="h-10 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs text-soc-text outline-none">
                    {frameworkOptions.map((option) => <option key={option} value={option}>{option === 'all' ? 'All frameworks' : option}</option>)}
                  </select>
                  <select aria-label="Status filter" value={statusFilter} onChange={(event) => { setStatusFilter(event.target.value); setPage(1); }} className="h-10 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs text-soc-text outline-none">
                    {statusOptions.map((option) => <option key={option} value={option}>{option === 'all' ? 'All statuses' : option}</option>)}
                  </select>
                  <select aria-label="Source filter" value={sourceFilter} onChange={(event) => { setSourceFilter(event.target.value); setPage(1); }} className="h-10 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs text-soc-text outline-none">
                    {sourceOptions.map((option) => <option key={option} value={option}>{option === 'all' ? 'All sources' : option}</option>)}
                  </select>
                  <select aria-label="Severity filter" value={severityFilter} onChange={(event) => { setSeverityFilter(event.target.value); setPage(1); }} className="h-10 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs text-soc-text outline-none">
                    {['all', 'critical', 'high', 'medium', 'low'].map((option) => <option key={option} value={option}>{option === 'all' ? 'All severities' : option}</option>)}
                  </select>
                </div>
              </div>

              {message && <div className="mx-4 mt-4 rounded-lg border border-cyan-300/25 bg-cyan-300/10 px-3 py-2 text-sm text-cyan-100">{message}</div>}

              <div className="overflow-x-auto">
                <table className="w-full min-w-[1080px]">
                  <thead>
                    <tr className="border-b border-soc-border text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">
                      {[
                        ['control_id', 'Control ID'], ['title', 'Objective'], ['framework_id', 'Framework'], ['owner', 'Owner'], ['status', 'Status'], ['score', 'Score'], ['evidence_count', 'Evidence'], ['findings_count', 'Findings'], ['last_assessed', 'Last Assessed'], ['freshness', 'Freshness']
                      ].map(([key, label]) => (
                        <th key={key} className="px-4 py-3"><button className="inline-flex items-center gap-1" onClick={() => setSort(key as SortKey)}>{label}<SlidersHorizontal className="h-3 w-3" /></button></th>
                      ))}
                      <th className="px-4 py-3">Action</th>
                    </tr>
                  </thead>
                  <tbody>
                    {visibleControls.length === 0 ? (
                      <tr><td colSpan={11} className="px-4 py-8"><EmptyState title="No live data available" detail="No controls match the current filters, or the backend has no configured controls/evidence." /></td></tr>
                    ) : visibleControls.map((control) => (
                      <tr key={text(control, 'id') || text(control, 'control_id')} className="border-b border-soc-border/60 hover:bg-cyan-300/5">
                        <td className="px-4 py-3 font-soc-mono text-xs font-semibold text-cyan-200">{text(control, 'control_id')}</td>
                        <td className="max-w-[280px] px-4 py-3"><div className="truncate text-sm font-medium text-soc-text">{text(control, 'title') || text(control, 'control_name')}</div><div className="truncate text-xs text-soc-text-dim">{text(control, 'objective') || text(control, 'description')}</div></td>
                        <td className="px-4 py-3 text-xs text-soc-text-dim">{text(control, 'framework_id')}</td>
                        <td className="px-4 py-3 text-xs text-soc-text-dim">{text(control, 'owner', 'Unassigned')}</td>
                        <td className="px-4 py-3"><span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase ${statusTone(text(control, 'status'))}`}>{text(control, 'status', 'not_assessed')}</span></td>
                        <td className="px-4 py-3 font-soc-mono text-xs text-soc-text">{formatMetric(num(control, 'score'), '%')}</td>
                        <td className="px-4 py-3 text-xs text-soc-text-dim">{num(control, 'evidence_count') ?? 0} total / {num(control, 'wazuh_evidence_count') ?? 0} Wazuh</td>
                        <td className="px-4 py-3 text-xs text-soc-text-dim">{num(control, 'findings_count') ?? 0}</td>
                        <td className="px-4 py-3 font-soc-mono text-[11px] text-soc-text-dim">{formatDate(control.last_assessed)}</td>
                        <td className="px-4 py-3"><span className={`rounded border px-2 py-0.5 text-[10px] font-semibold ${statusTone(text(control, 'freshness'))}`}>{text(control, 'freshness', 'missing')}</span></td>
                        <td className="px-4 py-3">
                          <button className="inline-flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-surface px-2.5 text-xs font-semibold text-soc-text hover:border-cyan-300/50" onClick={() => setSelectedControlId(text(control, 'control_id'))}><Eye className="h-3.5 w-3.5" />Detail</button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <div className="flex items-center justify-between gap-3 border-t border-soc-border px-4 py-3 text-xs text-soc-text-dim">
                <span>{filteredControls.length} controls</span>
                <div className="flex items-center gap-2">
                  <button className="grid h-8 w-8 place-items-center rounded border border-soc-border bg-soc-surface disabled:opacity-40" disabled={currentPage === 1} onClick={() => setPage(currentPage - 1)}><ChevronLeft className="h-4 w-4" /></button>
                  <span className="font-soc-mono">{currentPage} / {pageCount}</span>
                  <button className="grid h-8 w-8 place-items-center rounded border border-soc-border bg-soc-surface disabled:opacity-40" disabled={currentPage === pageCount} onClick={() => setPage(currentPage + 1)}><ChevronRight className="h-4 w-4" /></button>
                </div>
              </div>
            </div>

            <aside className="min-w-0 space-y-4">
              <div className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
                <div className="mb-3 flex items-start justify-between gap-3">
                  <div>
                    <div className="text-sm font-semibold text-soc-text">Assurance Detail</div>
                    <div className="mt-1 text-xs text-soc-text-dim">Control evidence, findings and assessment reasoning.</div>
                  </div>
                  {selectedControl && <button className="rounded border border-soc-border bg-soc-surface p-1.5 text-soc-text-dim hover:text-soc-text" onClick={() => setSelectedControlId('')}><X className="h-4 w-4" /></button>}
                </div>
                {!selectedControl ? <EmptyState title="No control selected" detail="Select a control from the matrix to inspect assurance details." /> : (
                  <div className="space-y-4">
                    <div>
                      <div className="font-soc-mono text-xs text-cyan-200">{text(selectedControl, 'control_id')}</div>
                      <div className="mt-1 text-base font-semibold text-soc-text">{text(selectedControl, 'title') || text(selectedControl, 'control_name')}</div>
                      <div className="mt-2 text-xs leading-5 text-soc-text-dim">{text(selectedControl, 'objective') || text(selectedControl, 'description')}</div>
                    </div>
                    <div className="grid grid-cols-3 gap-2 text-center">
                      <div className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="text-lg font-semibold text-soc-text">{formatMetric(num(selectedControl, 'score'), '%')}</div><div className="text-[10px] uppercase tracking-widest text-soc-border-light">Score</div></div>
                      <div className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="text-lg font-semibold text-soc-text">{selectedEvidence.length}</div><div className="text-[10px] uppercase tracking-widest text-soc-border-light">Evidence</div></div>
                      <div className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="text-lg font-semibold text-soc-text">{selectedFindings.length}</div><div className="text-[10px] uppercase tracking-widest text-soc-border-light">Findings</div></div>
                    </div>
                    <div>
                      <div className="mb-2 text-xs font-semibold uppercase tracking-widest text-soc-border-light">Score Explanation</div>
                      <div className="space-y-1.5">
                        {rows(selectedControl.score_explanation).length === 0 && Array.isArray(selectedControl.score_explanation)
                          ? (selectedControl.score_explanation as JsonValue[]).map((reason, index) => <div key={index} className="rounded border border-soc-border bg-soc-surface px-3 py-2 text-xs text-soc-text-dim">{String(reason)}</div>)
                          : <div className="rounded border border-soc-border bg-soc-surface px-3 py-2 text-xs text-soc-text-dim">{text(selectedControl, 'status') === 'not_assessed' ? 'Not assessed' : 'No explanation returned by backend.'}</div>}
                      </div>
                    </div>
                    <div>
                      <div className="mb-2 text-xs font-semibold uppercase tracking-widest text-soc-border-light">Evidence Chain</div>
                      {selectedEvidence.length === 0 ? <EmptyState title="No live data available" detail="This control has no linked evidence records." /> : (
                        <div className="space-y-2">
                          {selectedEvidence.slice(0, 5).map((item) => (
                            <div key={text(item, 'id')} className="rounded-lg border border-soc-border bg-soc-surface p-3">
                              <div className="flex items-start justify-between gap-2">
                                <div className="min-w-0">
                                  <div className="truncate text-xs font-semibold text-soc-text">{text(item, 'title') || text(item, 'summary')}</div>
                                  <div className="mt-1 text-[10px] text-soc-text-dim">{sourceLabel(text(item, 'source') || text(item, 'source_type'))} | {formatDate(item.collected_at)}</div>
                                </div>
                                <span className={`shrink-0 rounded border px-2 py-0.5 text-[10px] font-semibold ${statusTone(text(item, 'freshness'))}`}>{text(item, 'freshness', 'unknown')}</span>
                              </div>
                              <div className="mt-2 flex flex-wrap gap-2 text-[10px] text-soc-border-light">
                                <span className="inline-flex items-center gap-1"><ShieldCheck className="h-3 w-3" />{text(item, 'confidence', 'unverified')}</span>
                                <span className="inline-flex items-center gap-1"><Link2 className="h-3 w-3" />{text(row(item.evidence_lineage), 'raw_source_pointer', 'No raw pointer')}</span>
                              </div>
                            </div>
                          ))}
                        </div>
                      )}
                    </div>
                    <div className="grid gap-2 md:grid-cols-2">
                      <button className="inline-flex h-9 items-center justify-center gap-2 rounded-lg bg-emerald-300 px-3 text-xs font-semibold text-soc-base disabled:opacity-60" disabled={assessing} onClick={() => void runAssessment(text(selectedControl, 'control_id'))}><PlayCircle className="h-3.5 w-3.5" />Run assessment</button>
                      <button className="inline-flex h-9 items-center justify-center gap-2 rounded-lg border border-soc-border bg-soc-surface px-3 text-xs font-semibold text-soc-text" onClick={() => onOpenDrawer?.({ kind: 'packet', title: text(selectedControl, 'control_id'), summary: text(selectedControl, 'title'), detail: text(selectedControl, 'status'), module: 'compliance', context: { control_id: text(selectedControl, 'control_id'), status: text(selectedControl, 'status'), evidence_count: selectedEvidence.length, findings_count: selectedFindings.length, remediation_count: selectedRemediation.length } })}><Eye className="h-3.5 w-3.5" />Open packet</button>
                    </div>
                  </div>
                )}
              </div>

              <div className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
                <div className="mb-3 flex items-center gap-2 text-sm font-semibold text-soc-text"><Filter className="h-4 w-4 text-cyan-300" />Evidence Chain of Custody</div>
                {evidence.length === 0 ? <EmptyState title="No live data available" detail="No evidence records were returned by the GRC API." /> : (
                  <div className="space-y-3">
                    <div className="grid grid-cols-2 gap-2 text-xs">
                      {['current', 'stale', 'missing', 'unverified'].map((label) => <div key={label} className="rounded border border-soc-border bg-soc-surface p-2 text-soc-text-dim"><span className="font-semibold text-soc-text">{label === 'missing' ? controls.filter((control) => (num(control, 'evidence_count') ?? 0) === 0).length : evidence.filter((item) => text(item, 'freshness') === label || text(item, 'confidence') === label).length}</span> {label}</div>)}
                    </div>
                    <div className="space-y-2">
                      {sourceMix.map((item) => <div key={item.label} className="flex items-center gap-2 text-xs"><span className="w-32 truncate text-soc-text-dim">{item.label}</span><div className="h-2 flex-1 overflow-hidden rounded-full bg-soc-border/40"><div className="h-full rounded-full bg-cyan-300" style={{ width: `${Math.max(6, (item.count / Math.max(1, evidence.length)) * 100)}%` }} /></div><span className="font-soc-mono text-soc-text">{item.count}</span></div>)}
                    </div>
                  </div>
                )}
              </div>
            </aside>
          </section>

          <section className="grid gap-4 xl:grid-cols-3">
            <div className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
              <div className="mb-3 flex items-center gap-2 text-sm font-semibold text-soc-text"><ShieldAlert className="h-4 w-4 text-rose-300" />Risk Treatment / Findings</div>
              <div className="grid grid-cols-4 gap-2">
                {findingSeverity.map((item) => <div key={item.level} className="rounded border border-soc-border bg-soc-surface p-2 text-center"><div className={`mx-auto mb-2 h-2 w-8 rounded-full ${severityTone(item.level)}`} /><div className="text-lg font-semibold text-soc-text">{item.count}</div><div className="text-[10px] uppercase text-soc-border-light">{item.level}</div></div>)}
              </div>
              <div className="mt-4 space-y-2">
                {findings.slice(0, 4).map((finding) => <div key={text(finding, 'id')} className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="text-xs font-semibold text-soc-text">{text(finding, 'title')}</div><div className="mt-1 text-[10px] uppercase tracking-widest text-soc-border-light">{text(finding, 'severity')} | {text(finding, 'control_id')}</div></div>)}
                {findings.length === 0 && <EmptyState title="No live data available" detail="No findings were generated from current assessments and evidence." />}
              </div>
            </div>

            <div className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
              <div className="mb-3 flex items-center gap-2 text-sm font-semibold text-soc-text"><Activity className="h-4 w-4 text-emerald-300" />Remediation Progress</div>
              {remediation.length === 0 ? <EmptyState title="No live data available" detail="No open remediation tasks were derived from findings." /> : (
                <div className="space-y-2">{remediation.slice(0, 6).map((item) => <div key={text(item, 'id')} className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="flex items-start justify-between gap-2"><div className="text-xs font-semibold text-soc-text">{text(item, 'finding_title')}</div><span className={`rounded border px-2 py-0.5 text-[10px] ${statusTone(text(item, 'severity'))}`}>{text(item, 'severity')}</span></div><div className="mt-2 text-[10px] text-soc-text-dim">Owner: {text(item, 'owner', 'Unassigned')} | SLA: {text(item, 'sla_status', 'open')}</div></div>)}</div>
              )}
            </div>

            <div className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
              <div className="mb-3 flex items-center gap-2 text-sm font-semibold text-soc-text"><Layers className="h-4 w-4 text-fuchsia-200" />Risk Register</div>
              {risks.length === 0 ? <EmptyState title="No live data available" detail="No active risks were derived from findings." /> : (
                <div className="space-y-2">{risks.slice(0, 6).map((risk) => <div key={text(risk, 'id')} className="rounded-lg border border-soc-border bg-soc-surface p-3"><div className="text-xs font-semibold text-soc-text">{text(risk, 'title')}</div><div className="mt-1 flex flex-wrap gap-2 text-[10px] text-soc-border-light"><span>{text(risk, 'severity')}</span><span>{text(risk, 'likelihood')}</span><span>{text(risk, 'impact')}</span></div></div>)}</div>
              )}
            </div>
          </section>

          <section className="rounded-lg border border-white/10 bg-soc-container/90 p-4">
            <div className="flex flex-col gap-3 md:flex-row md:items-center md:justify-between">
              <div>
                <div className="text-sm font-semibold text-soc-text">Wazuh Compliance / SCA</div>
                <div className="mt-1 text-xs text-soc-text-dim">Manager API, SCA, vulnerability detector, alert indexer and integrity monitoring evidence.</div>
              </div>
              <span className={`rounded border px-2 py-1 text-[10px] font-semibold uppercase tracking-widest ${statusTone(text(wazuhDiagnostics, 'source', metadata.source))}`}>{text(wazuhDiagnostics, 'source', metadata.source)}</span>
            </div>
            {!wazuh.has_live_data ? (
              <div className="mt-4"><EmptyState title="No live data available" detail={metadata.degraded ? metadata.warnings.join(' | ') || 'Wazuh backend unavailable.' : 'No Wazuh evidence was returned by the backend.'} /></div>
            ) : (
              <div className="mt-4 grid gap-4 lg:grid-cols-4">
                <div className="rounded-lg border border-soc-border bg-soc-surface p-4"><div className="text-xs uppercase tracking-widest text-soc-border-light">Agent Compliance Status</div><div className="mt-3 text-3xl font-semibold text-soc-text">{num(row(wazuh.agents), 'total') ?? 0}</div><div className="mt-2 text-xs text-soc-text-dim">Agents collected from Wazuh Manager</div></div>
                <div className="rounded-lg border border-soc-border bg-soc-surface p-4"><div className="text-xs uppercase tracking-widest text-soc-border-light">SCA Policy Coverage</div><div className="mt-3 text-3xl font-semibold text-soc-text">{num(row(wazuh.sca), 'policy_count') ?? 0}</div><div className="mt-2 text-xs text-soc-text-dim">Failed checks: {num(row(wazuh.sca), 'failed_checks') ?? 0}</div></div>
                <div className="rounded-lg border border-soc-border bg-soc-surface p-4"><div className="text-xs uppercase tracking-widest text-soc-border-light">Vulnerability Heatmap</div><div className="mt-3 flex items-end gap-1">{['critical', 'high', 'medium', 'low'].map((level) => { const count = num(row(row(wazuh.vulnerabilities).by_severity), level) ?? 0; return <div key={level} className={`w-8 rounded-t ${severityTone(level)}`} style={{ height: `${Math.max(8, count * 8)}px` }} title={`${level}: ${count}`} />; })}</div></div>
                <div className="rounded-lg border border-soc-border bg-soc-surface p-4"><div className="text-xs uppercase tracking-widest text-soc-border-light">MITRE Alert Coverage</div><div className="mt-3 text-3xl font-semibold text-soc-text">{Array.isArray(row(wazuh.monitoring).mitre) ? (row(wazuh.monitoring).mitre as unknown[]).length : 0}</div><div className="mt-2 text-xs text-soc-text-dim">Techniques observed in Wazuh alerts</div></div>
              </div>
            )}
          </section>
        </>
      )}
    </div>
  );
}
