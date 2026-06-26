import { FileCheck, Shield, CheckCircle, XCircle, AlertTriangle, ArrowRight, Sparkles, PlayCircle } from 'lucide-react';
import { useState, useEffect } from 'react';
import { api } from '../../services/api';
import type { ComplianceAssessment, ComplianceControl, ComplianceEvidence, ComplianceFramework, ShellProps } from '../../types';

export default function ComplianceCenter({ onOpenDrawer, onNavigate }: ShellProps) {
  const [frameworks, setFrameworks] = useState<ComplianceFramework[]>([]);
  const [controls, setControls] = useState<ComplianceControl[]>([]);
  const [assessments, setAssessments] = useState<ComplianceAssessment[]>([]);
  const [evidence, setEvidence] = useState<ComplianceEvidence[]>([]);
  const [verifying, setVerifying] = useState(false);
  const [verificationMessage, setVerificationMessage] = useState('');
  const [verificationError, setVerificationError] = useState('');

  const loadCompliance = async () => {
    try {
      const {
        frameworks: loadedFrameworks,
        controls: loadedControls,
        assessments: loadedAssessments,
        evidence: loadedEvidence
      } = await api.getCompliance();
        setFrameworks(loadedFrameworks);
        setControls(loadedControls);
        setAssessments(loadedAssessments);
        setEvidence(loadedEvidence);
    } catch {
      setFrameworks([]);
      setControls([]);
      setAssessments([]);
      setEvidence([]);
    }
  };

  useEffect(() => {
    void loadCompliance();
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';
  const totalControls = controls.length || frameworks.reduce((acc, f) => acc + f.controlsCount, 0);
  const compliantCount = assessments.filter((assessment) => assessment.status === 'compliant').length;
  const partialCount = assessments.filter((assessment) => assessment.status === 'partial').length;
  const nonCompliantCount = assessments.filter((assessment) => assessment.status === 'non_compliant').length;
  const notAssessedCount = assessments.filter((assessment) => assessment.status === 'not_applicable').length;
  const complianceScore = assessments.length ? Math.round((compliantCount / assessments.length) * 100) : 0;
  const latestEvidence = evidence[0]?.collectedAt;

  const evidenceForControl = (controlId: string) => evidence.filter((item) => item.controlId === controlId);
  const latestAssessmentForControl = (controlId: string) => assessments.find((assessment) => assessment.controlId === controlId);
  const complianceScoreForFramework = (frameworkId: string) => {
    const frameworkAssessments = assessments.filter((assessment) => assessment.frameworkId === frameworkId);
    if (!frameworkAssessments.length) return 0;
    return Math.round((frameworkAssessments.filter((assessment) => assessment.status === 'compliant').length / frameworkAssessments.length) * 100);
  };

  const openControlDrawer = (control: ComplianceControl) => {
    const controlEvidence = evidenceForControl(control.controlId);
    const latestAssessment = latestAssessmentForControl(control.controlId);
    onOpenDrawer?.({
      kind: 'packet',
      title: `${control.controlId} ${control.controlName}`,
      summary: 'Compliance control evidence, latest assessment, and verification source.',
      detail: `${control.verificationType || 'manual'} • ${latestAssessment?.status || 'not assessed'}`,
      module: 'compliance',
      context: {
        framework_id: control.frameworkId,
        control_id: control.controlId,
        control_name: control.controlName,
        verification_type: control.verificationType || 'manual',
        automated: control.automated,
        required: control.required,
        latest_status: latestAssessment?.status || 'not assessed',
        findings: latestAssessment?.findings || 'No assessment findings recorded yet',
        evidence: controlEvidence.map((item) => ({
          result: item.result,
          source_type: item.sourceType,
          summary: item.summary,
          collected_at: item.collectedAt.toISOString(),
          details: item.details
        }))
      }
    });
  };

  const handleVerify = async (frameworkId?: string) => {
    setVerifying(true);
    setVerificationMessage('');
    setVerificationError('');

    try {
      const result = await api.runComplianceVerification(frameworkId);
      setVerificationMessage(result.message || `Verified ${result.controlsVerified} controls.`);
      await loadCompliance();
    } catch (error) {
      setVerificationError(error instanceof Error ? error.message : 'Compliance verification failed');
    } finally {
      setVerifying(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Governance</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Compliance Center</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Regulatory frameworks, control coverage, and assessment posture in a board-ready shell.
            </p>
          </div>
          <div className="grid gap-2 sm:grid-cols-3">
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Frameworks</div>
              <div className="mt-1 text-lg font-semibold text-white">{frameworks.length}</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Compliance</div>
              <div className="mt-1 text-lg font-semibold text-white">{complianceScore}%</div>
            </div>
            <div className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3">
              <div className="text-xs uppercase tracking-[0.22em] text-slate-400">Controls</div>
              <div className="mt-1 text-lg font-semibold text-white">{totalControls}</div>
            </div>
          </div>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Database verified</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Framework coverage</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">
            {latestEvidence ? `Evidence ${new Date(latestEvidence).toLocaleString()}` : 'Awaiting evidence'}
          </span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Frameworks', value: frameworks.length, icon: FileCheck, detail: 'Open framework inventory.' },
          { label: 'Compliance Score', value: `${complianceScore}%`, icon: Shield, detail: 'Inspect governance score.' },
          { label: 'Controls', value: totalControls, icon: CheckCircle, detail: 'Review total controls.' },
          { label: 'Non-Compliant', value: nonCompliantCount, icon: XCircle, detail: 'Review gaps and exceptions.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onOpenDrawer?.({ kind: 'packet', title: stat.label, summary: stat.detail, detail: 'Open compliance posture details.', module: 'compliance' })}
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

      <div className={panel}>
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <h3 className="text-xl font-semibold text-white">Compliance Verification Lifecycle</h3>
            <p className="mt-1 max-w-3xl text-sm leading-6 text-slate-400">
              Verification is database-backed: configured controls select real evidence from assets, vulnerability findings,
              integration health, syslog ingestion, and incidents. The system then writes evidence rows and assessment outcomes.
            </p>
          </div>
          <button
            className="inline-flex items-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 text-sm font-semibold text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
            disabled={verifying || controls.length === 0}
            onClick={() => void handleVerify()}
          >
            <PlayCircle className="h-4 w-4" />
            {verifying ? 'Verifying...' : 'Run verification'}
          </button>
        </div>
        <div className="mt-5 grid gap-3 md:grid-cols-5">
          {['Framework', 'Controls', 'Evidence Sources', 'Assessment', 'Remediation'].map((step, index) => (
            <div key={step} className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
              <div className="text-xs uppercase tracking-[0.22em] text-cyan-200">Step {index + 1}</div>
              <div className="mt-2 font-medium text-white">{step}</div>
            </div>
          ))}
        </div>
        {verificationError && <div className="mt-4 rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{verificationError}</div>}
        {verificationMessage && <div className="mt-4 rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{verificationMessage}</div>}
        {controls.length === 0 && (
          <div className="mt-4 rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-4 text-sm text-slate-400">
            No controls are configured yet. Add framework controls through the API or installer seed before running verification.
          </div>
        )}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.2fr_0.8fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Compliance Frameworks</h3>
              <p className="mt-1 text-sm text-slate-400">Click a framework for controls, assessment, and evidence.</p>
            </div>
            <button className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onNavigate?.('settings')}>
              Open settings
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Framework</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Category</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Controls</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Compliance</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Last Assessment</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {frameworks.map((framework) => {
                  const frameworkScore = complianceScoreForFramework(framework.id);
                  const frameworkControls = controls.filter((control) => control.frameworkId === framework.id);
                  return (
                  <tr key={framework.id} className="cursor-pointer hover:bg-white/5" onClick={() => onOpenDrawer?.({ kind: 'packet', title: framework.frameworkName, summary: 'Open compliance framework details.', detail: `${framework.frameworkCode} • ${frameworkControls.length || framework.controlsCount} controls`, module: 'compliance', context: { controls: frameworkControls.length, evidence: evidence.filter((item) => item.frameworkId === framework.id).length } })}>
                    <td className="px-4 py-4">
                      <div className="font-medium text-white">{framework.frameworkName}</div>
                      <div className="text-sm text-slate-400">{framework.version} • {framework.authority}</div>
                    </td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${framework.category === 'regulatory' ? 'bg-rose-500/10 text-rose-300' : 'bg-cyan-500/10 text-cyan-200'}`}>
                        {framework.category}
                      </span>
                    </td>
                    <td className="px-4 py-4 text-sm text-white">{frameworkControls.length || framework.controlsCount}</td>
                    <td className="px-4 py-4">
                      <div className="flex items-center gap-3">
                        <div className="h-2 w-24 rounded-full bg-white/10">
                          <div className="h-2 rounded-full bg-emerald-500" style={{ width: `${frameworkScore}%` }} />
                        </div>
                        <span className="text-sm text-white">{frameworkScore}%</span>
                      </div>
                    </td>
                    <td className="px-4 py-4 text-sm text-slate-400">{framework.lastAssessment ? new Date(framework.lastAssessment).toLocaleDateString() : 'Never'}</td>
                    <td className="px-4 py-4">
                      <button
                        className="text-sm font-medium text-cyan-300 hover:text-cyan-200"
                        onClick={(event) => {
                          event.stopPropagation();
                          void handleVerify(framework.id);
                        }}
                      >
                        Verify
                      </button>
                    </td>
                  </tr>
                );})}
              </tbody>
            </table>
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Control Evidence</h3>
                <p className="mt-1 text-sm text-slate-400">Latest verifiable control state from real platform tables.</p>
              </div>
              <Shield className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {controls.length ? controls.slice(0, 6).map((control) => {
                const latestAssessment = latestAssessmentForControl(control.controlId);
                const controlEvidence = evidenceForControl(control.controlId);
                return (
                  <button
                    key={control.id}
                    className="w-full rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                    onClick={() => openControlDrawer(control)}
                  >
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div>
                        <div className="font-medium text-white">{control.controlId} {control.controlName}</div>
                        <div className="mt-1 text-xs text-slate-400">{control.verificationType || 'manual'} • {controlEvidence.length} evidence rows</div>
                      </div>
                      <span className={`rounded-full px-3 py-1 text-xs font-medium ${latestAssessment?.status === 'compliant' ? 'bg-emerald-500/10 text-emerald-200' : latestAssessment?.status === 'non_compliant' ? 'bg-rose-500/10 text-rose-200' : 'bg-amber-500/10 text-amber-200'}`}>
                        {latestAssessment?.status || 'not assessed'}
                      </span>
                    </div>
                    <div className="mt-3 text-sm text-slate-300">{controlEvidence[0]?.summary || 'No evidence collected yet.'}</div>
                  </button>
                );
              }) : (
                <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                  No controls configured. Compliance verification needs controls mapped to real evidence sources.
                </div>
              )}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Recent Assessments</h3>
                <p className="mt-1 text-sm text-slate-400">Recent control evaluations and outcomes.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {assessments.length ? assessments.map((assessment) => (
                <button key={assessment.id} className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10" onClick={() => onOpenDrawer?.({ kind: 'packet', title: assessment.controlId, summary: 'Open assessment details.', detail: `${assessment.frameworkId} • ${assessment.status} • ${new Date(assessment.assessmentDate).toLocaleDateString()}`, module: 'compliance' })}>
                  <div>
                    <div className="font-medium text-white">{assessment.controlId}</div>
                    <div className="mt-1 text-sm text-slate-400">{assessment.frameworkId}</div>
                  </div>
                  <div className="flex items-center gap-2">
                    {assessment.status === 'compliant' ? <CheckCircle className="h-5 w-5 text-emerald-300" /> : <AlertTriangle className="h-5 w-5 text-amber-300" />}
                    <span className="text-sm text-slate-400">{new Date(assessment.assessmentDate).toLocaleDateString()}</span>
                  </div>
                </button>
              )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No assessments recorded yet.</div>}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Control Status</h3>
                <p className="mt-1 text-sm text-slate-400">Truthful posture rollup for leadership and operators.</p>
              </div>
              <Shield className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-4">
              <div className="flex items-center justify-between">
                <span className="text-slate-400">Compliant</span>
                <span className="text-xl font-bold text-emerald-300">{compliantCount}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-slate-400">Partial</span>
                <span className="text-xl font-bold text-amber-300">{partialCount}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-slate-400">Non-Compliant</span>
                <span className="text-xl font-bold text-rose-300">{nonCompliantCount}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-slate-400">Not Assessed</span>
                <span className="text-xl font-bold text-slate-300">{notAssessedCount}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
