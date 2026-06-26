const WazuhGrcService = require('./WazuhGrcService');

const REQUIRED_FRAMEWORKS = [
  { id: 'catalog-iso-27001-2022', framework_name: 'ISO/IEC 27001:2022', framework_code: 'ISO27001', version: '2022', authority: 'ISO', category: 'industry' },
  { id: 'catalog-nist-csf-2', framework_name: 'NIST Cybersecurity Framework 2.0', framework_code: 'NIST-CSF', version: '2.0', authority: 'NIST', category: 'industry' },
  { id: 'catalog-pci-dss', framework_name: 'PCI DSS', framework_code: 'PCI-DSS', version: '', authority: 'PCI SSC', category: 'regulatory' },
  { id: 'catalog-hipaa', framework_name: 'HIPAA', framework_code: 'HIPAA', version: '', authority: 'HHS', category: 'regulatory' },
  { id: 'catalog-gdpr', framework_name: 'GDPR', framework_code: 'GDPR', version: '', authority: 'European Union', category: 'regulatory' }
];

const WAZUH_CONTROL_MAPPINGS = [
  {
    id: 'wazuh-asset-coverage',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-ASSET-COVERAGE',
    control_name: 'Endpoint inventory and monitoring coverage',
    description: 'Wazuh Manager agent inventory backs endpoint coverage and asset inventory controls.',
    category: 'asset-management',
    owner: 'SOC',
    framework_mappings: ['ISO27001 A.5.9', 'NIST CSF ID.AM', 'PCI DSS 12.5']
  },
  {
    id: 'wazuh-sca-compliance',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-SCA-COMPLIANCE',
    control_name: 'Secure configuration assessment',
    description: 'Wazuh SCA policy checks back configuration and benchmark readiness controls.',
    category: 'secure-configuration',
    owner: 'GRC',
    framework_mappings: ['ISO27001 A.8.9', 'NIST CSF PR.PS', 'PCI DSS 2.2']
  },
  {
    id: 'wazuh-vulnerability-management',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-VULNERABILITY-MANAGEMENT',
    control_name: 'Vulnerability detection and treatment',
    description: 'Wazuh vulnerability detector findings back vulnerability management and risk controls.',
    category: 'vulnerability-management',
    owner: 'Security Engineering',
    framework_mappings: ['ISO27001 A.8.8', 'NIST CSF ID.RA', 'PCI DSS 6.3']
  },
  {
    id: 'wazuh-logging-monitoring',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-LOGGING-MONITORING',
    control_name: 'Logging, monitoring and alerting',
    description: 'Wazuh alert history backs monitoring, detection and incident-response readiness controls.',
    category: 'monitoring',
    owner: 'SOC',
    framework_mappings: ['ISO27001 A.8.15', 'NIST CSF DE.CM', 'PCI DSS 10']
  },
  {
    id: 'wazuh-fim-configuration',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-FIM-CONFIGURATION',
    control_name: 'File integrity and configuration monitoring',
    description: 'Wazuh FIM, rootcheck and policy monitoring events back integrity controls.',
    category: 'integrity-monitoring',
    owner: 'Infrastructure',
    framework_mappings: ['ISO27001 A.8.9', 'NIST CSF PR.PS', 'PCI DSS 11.5']
  },
  {
    id: 'wazuh-incident-response',
    framework_id: 'wazuh-derived',
    control_id: 'WAZUH-INCIDENT-RESPONSE',
    control_name: 'Automated response and incident evidence',
    description: 'Wazuh active response and real SOAR records back incident-response controls.',
    category: 'incident-response',
    owner: 'SOC',
    framework_mappings: ['ISO27001 A.5.24', 'NIST CSF RS', 'PCI DSS 12.10']
  }
];

function nowIso() {
  return new Date().toISOString();
}

function toDate(value) {
  if (!value) return null;
  const date = new Date(value);
  return Number.isFinite(date.getTime()) ? date : null;
}

function ageHours(value) {
  const date = toDate(value);
  if (!date) return null;
  return (Date.now() - date.getTime()) / 36e5;
}

function freshness(value) {
  const hours = ageHours(value);
  if (hours === null) return 'unknown';
  if (hours <= 24 * 7) return 'current';
  return 'stale';
}

function meta(source, warnings = [], collectedAt = nowIso()) {
  return {
    source: warnings.length ? 'degraded' : source,
    last_collected_at: collectedAt,
    freshness: freshness(collectedAt),
    warnings: [...new Set(warnings)].filter(Boolean),
    degraded: warnings.length > 0
  };
}

function latestBy(items, keySelector, dateSelector) {
  const map = new Map();
  for (const item of items) {
    const key = keySelector(item);
    const existing = map.get(key);
    if (!existing || new Date(dateSelector(item)).getTime() > new Date(dateSelector(existing)).getTime()) {
      map.set(key, item);
    }
  }
  return map;
}

function normalizeEvidence(row) {
  const collectedAt = row.collected_at || row.collectedAt;
  return {
    id: row.id,
    framework_id: row.framework_id || row.frameworkId,
    control_id: row.control_id || row.controlId,
    title: row.title || row.summary || row.control_id || row.controlId,
    source_type: row.source_type || row.sourceType || row.source || 'grc-engine',
    source: row.source || row.source_type || row.sourceType || 'grc-engine',
    source_id: row.source_id || row.sourceId || null,
    result: row.result || 'partial',
    summary: row.summary || '',
    details: row.details || {},
    collected_at: collectedAt,
    freshness: row.freshness || freshness(collectedAt),
    confidence: row.confidence || (String(row.source_type || row.sourceType || '').includes('manual') ? 'medium' : 'high'),
    evidence_lineage: row.evidence_lineage || {
      source: row.source_type || row.sourceType || 'grc-engine',
      collected_at: collectedAt,
      raw_source_pointer: row.source_id || row.sourceId || null
    }
  };
}

function scoreControl(control, evidence, assessment, wazuhUnavailable) {
  const reasons = [];
  if (!evidence.length) {
    reasons.push('No linked evidence records are available.');
    return { status: 'not_assessed', score: null, reasons };
  }

  let score = 100;
  const failed = evidence.filter((item) => item.result === 'fail').length;
  const partial = evidence.filter((item) => item.result === 'partial').length;
  const stale = evidence.filter((item) => item.freshness === 'stale').length;
  const wazuhBacked = evidence.filter((item) => item.source === 'wazuh' || item.source_type === 'wazuh').length;

  if (failed) {
    score -= Math.min(55, failed * 20);
    reasons.push(`${failed} evidence record${failed === 1 ? '' : 's'} failed.`);
  }
  if (partial) {
    score -= Math.min(25, partial * 10);
    reasons.push(`${partial} evidence record${partial === 1 ? '' : 's'} partial.`);
  }
  if (stale) {
    score -= Math.min(25, stale * 8);
    reasons.push(`${stale} stale evidence record${stale === 1 ? '' : 's'}.`);
  }
  if (wazuhUnavailable && control.control_id?.startsWith('WAZUH-')) {
    score -= 25;
    reasons.push('Wazuh backend is unavailable or degraded.');
  }
  if (wazuhBacked) {
    score = Math.min(100, score + 5);
    reasons.push(`${wazuhBacked} Wazuh-backed evidence record${wazuhBacked === 1 ? '' : 's'} linked.`);
  }
  if (assessment?.status === 'non_compliant') {
    score = Math.min(score, 45);
    reasons.push('Latest assessment is non-compliant.');
  } else if (assessment?.status === 'partial') {
    score = Math.min(score, 70);
    reasons.push('Latest assessment is partial.');
  }

  score = Math.max(0, Math.round(score));
  const status = score >= 85 ? 'passed' : score >= 60 ? 'partial' : 'failed';
  return { status, score, reasons: reasons.length ? reasons : ['Recent evidence supports this control.'] };
}

function severityFromControl(controlScore, evidence) {
  const hasCritical = evidence.some((item) => {
    const details = JSON.stringify(item.details || {}).toLowerCase();
    return details.includes('critical');
  });
  if (hasCritical || (controlScore !== null && controlScore < 40)) return 'critical';
  if (controlScore !== null && controlScore < 60) return 'high';
  if (controlScore !== null && controlScore < 80) return 'medium';
  return 'low';
}

function grade(score) {
  if (score === null || score === undefined) return 'Not assessed';
  if (score >= 90) return 'A';
  if (score >= 80) return 'B';
  if (score >= 70) return 'C';
  if (score >= 60) return 'D';
  return 'F';
}

class GrcService {
  constructor(db, env = process.env) {
    this.db = db;
    this.wazuh = new WazuhGrcService(env);
  }

  async loadBaseData(includeWazuh = true) {
    const warnings = [];
    const [frameworksResult, controlsResult, assessmentsResult, evidenceResult] = await Promise.allSettled([
      this.db('compliance_frameworks').select('*').orderBy('created_at', 'desc'),
      this.db('compliance_controls').select('*').orderBy(['framework_id', 'control_id']),
      this.db('compliance_assessments').select('*').orderBy('assessment_date', 'desc'),
      this.db('compliance_evidence').select('*').orderBy('collected_at', 'desc')
    ]);

    const unwrap = (result, label) => {
      if (result.status === 'fulfilled') return result.value;
      warnings.push(`${label} unavailable: ${result.reason?.message || result.reason}`);
      return [];
    };

    const frameworks = unwrap(frameworksResult, 'Framework catalog');
    const controls = unwrap(controlsResult, 'Control catalog');
    const assessments = unwrap(assessmentsResult, 'Assessments');
    const dbEvidence = unwrap(evidenceResult, 'Evidence store').map(normalizeEvidence);

    let wazuhCollection = null;
    let wazuhEvidence = [];
    if (includeWazuh) {
      wazuhCollection = await this.wazuh.collect();
      warnings.push(...(wazuhCollection.warnings || []));
      wazuhEvidence = this.wazuh.toEvidence(wazuhCollection);
    }

    const wazuhControlIds = new Set(wazuhEvidence.map((item) => item.control_id));
    const mappedWazuhControls = WAZUH_CONTROL_MAPPINGS
      .filter((control) => wazuhControlIds.has(control.control_id))
      .map((control) => ({
        ...control,
        verification_type: 'wazuh',
        required: true,
        automated: true,
        enabled: true
      }));

    return {
      frameworks,
      controls: [...controls, ...mappedWazuhControls],
      assessments,
      evidence: [...wazuhEvidence, ...dbEvidence],
      wazuhCollection,
      metadata: meta(warnings.length ? 'degraded' : includeWazuh ? 'wazuh' : 'grc-engine', warnings)
    };
  }

  buildControls(base) {
    const evidenceByControl = new Map();
    for (const item of base.evidence) {
      const key = item.control_id;
      evidenceByControl.set(key, [...(evidenceByControl.get(key) || []), item]);
    }
    const assessmentByControl = latestBy(base.assessments, (item) => item.control_id, (item) => item.assessment_date);
    const wazuhUnavailable = Boolean(base.wazuhCollection?.degraded);

    return base.controls.map((control) => {
      const evidence = evidenceByControl.get(control.control_id) || [];
      const assessment = assessmentByControl.get(control.control_id);
      const scored = scoreControl(control, evidence, assessment, wazuhUnavailable);
      return {
        ...control,
        title: control.control_name,
        objective: control.description,
        owner: control.owner || 'Unassigned',
        status: scored.status,
        score: scored.score,
        score_explanation: scored.reasons,
        evidence_count: evidence.length,
        wazuh_evidence_count: evidence.filter((item) => item.source === 'wazuh' || item.source_type === 'wazuh').length,
        findings_count: scored.status === 'failed' || scored.status === 'partial' || scored.status === 'not_assessed' ? 1 : 0,
        last_assessed: assessment?.assessment_date || evidence[0]?.collected_at || null,
        freshness: evidence.length ? freshness(evidence[0]?.collected_at) : 'missing',
        framework_mappings: control.framework_mappings || [],
        evidence_lineage: evidence.map((item) => item.evidence_lineage)
      };
    });
  }

  buildFindings(controls, evidence) {
    return controls
      .filter((control) => ['failed', 'partial', 'not_assessed'].includes(control.status) || control.freshness === 'stale')
      .map((control) => {
        const controlEvidence = evidence.filter((item) => item.control_id === control.control_id);
        const severity = severityFromControl(control.score, controlEvidence);
        return {
          id: `finding-${control.control_id}`,
          title: control.status === 'not_assessed' ? `Evidence missing for ${control.control_id}` : `${control.control_id} assurance gap`,
          control_id: control.control_id,
          framework_id: control.framework_id,
          severity,
          status: 'open',
          owner: control.owner || 'Unassigned',
          reason: control.score_explanation.join(' '),
          linked_evidence: controlEvidence.map((item) => item.id),
          source: control.wazuh_evidence_count ? 'wazuh' : 'grc-engine',
          created_at: control.last_assessed || nowIso()
        };
      });
  }

  buildRemediation(findings) {
    return findings.map((finding) => {
      const dueDate = new Date();
      const days = finding.severity === 'critical' ? 7 : finding.severity === 'high' ? 14 : finding.severity === 'medium' ? 30 : 60;
      dueDate.setDate(dueDate.getDate() + days);
      return {
        id: `remediation-${finding.control_id}`,
        finding_id: finding.id,
        finding_title: finding.title,
        affected_control: finding.control_id,
        affected_framework: finding.framework_id,
        severity: finding.severity,
        sla_status: 'open',
        owner: finding.owner,
        suggested_remediation: finding.title.includes('missing')
          ? 'Collect authoritative evidence from Wazuh, application telemetry, asset DB, SOAR workflow, or an approved manual attestation.'
          : 'Review failed or stale evidence, validate the affected assets/findings, assign an owner, and attach updated evidence after remediation.',
        due_at: dueDate.toISOString(),
        linked_evidence: finding.linked_evidence,
        source: finding.source
      };
    });
  }

  buildRiskRegister(findings) {
    return findings.map((finding) => ({
      id: `risk-${finding.control_id}`,
      title: finding.title,
      severity: finding.severity,
      likelihood: finding.severity === 'critical' || finding.severity === 'high' ? 'elevated' : 'moderate',
      impact: finding.severity === 'critical' ? 'severe' : finding.severity,
      status: 'active',
      owner: finding.owner,
      linked_finding: finding.id,
      linked_control: finding.control_id,
      source: finding.source
    }));
  }

  buildFrameworkPosture(base, controls) {
    const configured = base.frameworks.map((framework) => {
      const frameworkControls = controls.filter((control) => control.framework_id === framework.id);
      return this.frameworkCard(framework, frameworkControls);
    });
    const requiredCards = REQUIRED_FRAMEWORKS.map((framework) => {
      const matching = configured.find((item) => item.framework_code === framework.framework_code || item.framework_name === framework.framework_name);
      return matching || this.frameworkCard({ ...framework, enabled: true, controls_count: 0 }, []);
    });
    const extras = configured.filter((item) => !requiredCards.some((required) => required.id === item.id));
    return [...requiredCards, ...extras];
  }

  frameworkCard(framework, controls) {
    const assessed = controls.filter((control) => control.score !== null && control.score !== undefined);
    const score = assessed.length ? Math.round(assessed.reduce((sum, control) => sum + control.score, 0) / assessed.length) : null;
    const evidenceControls = controls.filter((control) => control.evidence_count > 0).length;
    const failed = controls.filter((control) => control.status === 'failed').length;
    const partial = controls.filter((control) => control.status === 'partial').length;
    const passed = controls.filter((control) => control.status === 'passed').length;
    const notAssessed = controls.length - failed - partial - passed;
    return {
      ...framework,
      score,
      status: score === null ? 'Not assessed' : score >= 85 ? 'Strong' : score >= 65 ? 'Needs attention' : 'At risk',
      evidence_coverage: controls.length ? Math.round((evidenceControls / controls.length) * 100) : null,
      controls_passed: passed,
      controls_partial: partial,
      controls_failed: failed,
      controls_not_assessed: notAssessed,
      top_gap_reason: controls.length
        ? (controls.find((control) => control.status === 'failed' || control.status === 'not_assessed')?.score_explanation?.[0] || 'No material gap detected from available evidence.')
        : 'No mapped controls are configured for this framework.'
    };
  }

  auditReadiness(controls, findings, remediation, metadata) {
    if (!controls.length) {
      return {
        score: null,
        grade: 'Not assessed',
        wording: 'Operational readiness is not assessed because no controls are configured.',
        reasons: ['No GRC controls are configured.'],
        penalties: []
      };
    }

    const assessed = controls.filter((control) => control.score !== null && control.score !== undefined);
    let score = assessed.length ? Math.round(assessed.reduce((sum, control) => sum + control.score, 0) / assessed.length) : 0;
    const penalties = [];
    const noEvidence = controls.filter((control) => control.evidence_count === 0).length;
    const stale = controls.filter((control) => control.freshness === 'stale').length;
    const criticalHighFindings = findings.filter((finding) => ['critical', 'high'].includes(finding.severity)).length;
    const overdue = remediation.filter((item) => item.sla_status === 'overdue').length;

    if (noEvidence) {
      score -= Math.min(30, noEvidence * 5);
      penalties.push(`${noEvidence} controls have no evidence.`);
    }
    if (stale) {
      score -= Math.min(20, stale * 4);
      penalties.push(`${stale} controls have stale evidence.`);
    }
    if (criticalHighFindings) {
      score -= Math.min(30, criticalHighFindings * 8);
      penalties.push(`${criticalHighFindings} critical/high findings are open.`);
    }
    if (overdue) {
      score -= Math.min(20, overdue * 5);
      penalties.push(`${overdue} remediation tasks are overdue.`);
    }
    if (metadata.degraded) {
      score -= 15;
      penalties.push('Authoritative Wazuh/backend data is degraded or unavailable.');
    }

    score = Math.max(0, Math.min(100, Math.round(score)));
    return {
      score,
      grade: grade(score),
      wording: 'Operational audit readiness only. This does not claim certification or certified compliance.',
      reasons: penalties.length ? penalties : ['Evidence-backed controls are current and no open material findings were detected.'],
      penalties
    };
  }

  buildWazuhPanel(base) {
    const data = base.wazuhCollection?.data || {};
    return {
      has_live_data: Boolean((data.agents || []).length || (data.sca || []).length || (data.vulnerabilities || []).length || (data.alerts || []).length),
      diagnostics: {
        source: base.wazuhCollection?.source || 'degraded',
        degraded: Boolean(base.wazuhCollection?.degraded),
        warnings: base.wazuhCollection?.warnings || []
      },
      agents: {
        total: (data.agents || []).length,
        by_status: base.wazuhCollection?.summaries?.agents_by_status || {},
        records: data.agents || []
      },
      sca: {
        policies: data.sca || [],
        policy_count: (data.sca || []).length,
        failed_checks: (data.sca || []).reduce((sum, policy) => sum + Number(policy.fail || policy.failed || policy.checks?.fail || 0), 0)
      },
      vulnerabilities: {
        total: (data.vulnerabilities || []).length,
        by_severity: base.wazuhCollection?.summaries?.vulnerability_severity || {},
        records: data.vulnerabilities || []
      },
      monitoring: {
        alerts: (data.alerts || []).length,
        by_level: base.wazuhCollection?.summaries?.alerts_by_level || {},
        by_group: base.wazuhCollection?.summaries?.alerts_by_group || {},
        mitre: [...new Set(data.mitre || [])]
      },
      integrity: {
        fim_events: (data.fimEvents || []).length,
        rootcheck_events: (data.rootcheckEvents || []).length,
        active_response_events: (data.activeResponseEvents || []).length
      }
    };
  }

  async dashboard() {
    const base = await this.loadBaseData(true);
    const controls = this.buildControls(base);
    const findings = this.buildFindings(controls, base.evidence);
    const remediation = this.buildRemediation(findings);
    const riskRegister = this.buildRiskRegister(findings);
    const frameworks = this.buildFrameworkPosture(base, controls);
    const auditReadiness = this.auditReadiness(controls, findings, remediation, base.metadata);
    const currentEvidence = base.evidence.filter((item) => item.freshness === 'current').length;
    const staleEvidence = base.evidence.filter((item) => item.freshness === 'stale').length;
    const evidenceBackedControls = controls.filter((control) => control.evidence_count > 0).length;
    const wazuhPanel = this.buildWazuhPanel(base);

    return {
      success: true,
      metadata: {
        ...base.metadata,
        evidence_lineage: base.evidence.map((item) => item.evidence_lineage).filter(Boolean)
      },
      summary: {
        source: base.metadata.source,
        degraded: base.metadata.degraded,
        posture_score: controls.some((control) => control.score !== null)
          ? Math.round(controls.filter((control) => control.score !== null).reduce((sum, control) => sum + control.score, 0) / controls.filter((control) => control.score !== null).length)
          : null,
        audit_readiness: auditReadiness,
        frameworks: base.frameworks.length,
        controls: controls.length,
        evidence_records: base.evidence.length,
        evidence_coverage: controls.length ? Math.round((evidenceBackedControls / controls.length) * 100) : null,
        current_evidence: currentEvidence,
        stale_evidence: staleEvidence,
        open_findings: findings.length,
        critical_high_findings: findings.filter((finding) => ['critical', 'high'].includes(finding.severity)).length,
        active_risks: riskRegister.length,
        overdue_remediation: remediation.filter((item) => item.sla_status === 'overdue').length,
        wazuh_agents_monitored: wazuhPanel.agents.total,
        sca_failed_checks: wazuhPanel.sca.failed_checks,
        critical_vulnerabilities: Number(wazuhPanel.vulnerabilities.by_severity.critical || 0),
        last_evidence_refresh: base.evidence[0]?.collected_at || base.metadata.last_collected_at
      },
      frameworks,
      controls,
      evidence: base.evidence,
      findings,
      remediation,
      risk_register: riskRegister,
      reports: [],
      wazuh: wazuhPanel
    };
  }

  async diagnostics() {
    return this.wazuh.diagnostics();
  }
}

module.exports = GrcService;
