const GrcService = require('./GrcService');
const WazuhGrcService = require('./WazuhGrcService');

function tableQuery(rows) {
  return {
    select: () => ({ orderBy: async () => rows })
  };
}

function fakeDb(tables) {
  return (table) => tableQuery(tables[table] || []);
}

describe('GRC evidence engine', () => {
  it('returns degraded diagnostics without fabricated live metrics when Wazuh is not configured', async () => {
    const service = new GrcService(fakeDb({
      compliance_frameworks: [],
      compliance_controls: [],
      compliance_assessments: [],
      compliance_evidence: []
    }), {});

    const dashboard = await service.dashboard();

    expect(dashboard.metadata.degraded).toBe(true);
    expect(dashboard.summary.evidence_records).toBe(0);
    expect(dashboard.summary.wazuh_agents_monitored).toBe(0);
    expect(dashboard.summary.posture_score).toBeNull();
    expect(dashboard.summary.audit_readiness.grade).toBe('Not assessed');
  });

  it('maps controlled Wazuh fixture data into explainable evidence only from provided records', () => {
    const adapter = new WazuhGrcService({ WAZUH_API_URL: 'https://wazuh.local' });
    const evidence = adapter.toEvidence({
      source: 'wazuh',
      last_collected_at: '2026-06-07T00:00:00.000Z',
      warnings: [],
      degraded: false,
      data: {
        agents: [{ id: '001', name: 'endpoint-1', status: 'active' }],
        sca: [{ policy_id: 'cis-ubuntu', fail: 2 }],
        vulnerabilities: [{ cve: 'CVE-2026-0001', severity: 'critical', agent_id: '001' }],
        alerts: [{ id: 'alert-1', rule: { level: 12, groups: ['authentication'], mitre: { id: ['T1110'] } } }],
        fimEvents: [],
        rootcheckEvents: [],
        activeResponseEvents: [],
        mitre: ['T1110']
      },
      summaries: {
        agents_by_status: { active: 1 },
        vulnerability_severity: { critical: 1 },
        alerts_by_level: { 12: 1 },
        alerts_by_group: { authentication: 1 }
      }
    });

    expect(evidence.map((item) => item.id)).toEqual([
      'wazuh-agents-inventory',
      'wazuh-sca-compliance',
      'wazuh-vulnerability-detector',
      'wazuh-alert-monitoring'
    ]);
    expect(evidence.every((item) => item.source === 'wazuh')).toBe(true);
    expect(evidence.find((item) => item.id === 'wazuh-vulnerability-detector').result).toBe('fail');
  });
});
