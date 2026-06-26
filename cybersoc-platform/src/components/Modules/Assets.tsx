import { useEffect, useState } from 'react';
import { Cpu, Server, Monitor, Database, Shield, ArrowRight, Search, Save, Sparkles } from 'lucide-react';
import { api } from '../../services/api';
import type { Asset, AssetBaselineDeviation, AssetVulnerability, ShellProps } from '../../types';

export default function Assets({ onOpenDrawer, onNavigate }: ShellProps) {
  const [assets, setAssets] = useState<Asset[]>([]);
  const [loading, setLoading] = useState(true);
  const [creating, setCreating] = useState(false);
  const [scanning, setScanning] = useState(false);
  const [discoverError, setDiscoverError] = useState('');
  const [discoverSuccess, setDiscoverSuccess] = useState('');
  const [scanError, setScanError] = useState('');
  const [scanSuccess, setScanSuccess] = useState('');
  const [scanResults, setScanResults] = useState<Array<{ host: string; alive: boolean; hostname: string | null; openPorts: number[] }>>([]);
  const [vulnerabilities, setVulnerabilities] = useState<AssetVulnerability[]>([]);
  const [deviations, setDeviations] = useState<AssetBaselineDeviation[]>([]);
  const [vulnerabilitySaving, setVulnerabilitySaving] = useState(false);
  const [automationRunning, setAutomationRunning] = useState(false);
  const [vulnerabilityError, setVulnerabilityError] = useState('');
  const [vulnerabilitySuccess, setVulnerabilitySuccess] = useState('');
  const [automationMessage, setAutomationMessage] = useState('');
  const [draft, setDraft] = useState({
    name: '',
    ip: '',
    type: 'server' as Asset['type'],
    owner: '',
    location: '',
    os: '',
    criticality: 'medium' as Asset['criticality']
  });
  const [scanDraft, setScanDraft] = useState({
    subnet: '192.168.1.0/24',
    ports: '22,80,443,445,3389',
    mode: 'hybrid' as 'tcp' | 'icmp' | 'hybrid',
    createAssets: true,
    owner: 'Discovery',
    location: '',
    os: 'Unknown',
    criticality: 'medium' as Asset['criticality'],
    type: 'server' as Asset['type']
  });
  const [vulnerabilityDraft, setVulnerabilityDraft] = useState({
    assetId: '',
    title: '',
    cve: '',
    severity: 'high' as AssetVulnerability['severity'],
    cvss: '',
    source: 'manual',
    evidence: '',
    remediation: ''
  });

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [data, findingData, baselineData] = await Promise.all([
          api.getAssets(),
          api.getAssetVulnerabilities(),
          api.getAssetBaselineDeviations()
        ]);
        setAssets(data);
        setVulnerabilities(findingData);
        setDeviations(baselineData);
      } catch (error) {
        console.error('Error fetching assets:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
    const interval = setInterval(fetchData, 30000);
    return () => clearInterval(interval);
  }, []);

  const getStatusColor = (status: string) => {
    switch (status) {
      case 'online': return 'text-green-500 bg-green-500/10';
      case 'offline': return 'text-gray-500 bg-gray-500/10';
      case 'compromised': return 'text-red-500 bg-red-500/10';
      default: return 'text-yellow-500 bg-yellow-500/10';
    }
  };

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical': return 'border-rose-400/30 bg-rose-500/10 text-rose-200';
      case 'high': return 'border-orange-400/30 bg-orange-500/10 text-orange-200';
      case 'medium': return 'border-amber-400/30 bg-amber-500/10 text-amber-200';
      case 'low': return 'border-cyan-400/30 bg-cyan-500/10 text-cyan-200';
      default: return 'border-slate-400/30 bg-slate-500/10 text-slate-200';
    }
  };

  const vulnerabilitiesForAsset = (assetId: string) => vulnerabilities.filter((finding) => finding.assetId === assetId);

  const openAssetDrawer = (asset: Asset) => {
    const findings = vulnerabilitiesForAsset(asset.id);
    onOpenDrawer?.({
      kind: 'packet',
      title: asset.name,
      summary: findings.length
        ? `Inspect asset details, ownership, and ${findings.length} real vulnerability findings.`
        : 'Inspect asset details, ownership, and risk posture. No vulnerability findings are recorded yet.',
      detail: `${asset.ip} • ${asset.owner} • ${asset.os}`,
      module: 'assets',
      context: {
        asset_id: asset.id,
        asset_name: asset.name,
        ip_address: asset.ip,
        status: asset.status,
        risk_score: asset.riskScore,
        criticality: asset.criticality,
        owner: asset.owner,
        location: asset.location,
        operating_system: asset.os,
        vulnerabilities: asset.vulnerabilities,
        vulnerability_findings: findings.map((finding) => ({
          cve: finding.cve || 'N/A',
          title: finding.title,
          severity: finding.severity,
          cvss: finding.cvss || 'N/A',
          status: finding.status,
          source: finding.source,
          evidence: finding.evidence || 'No evidence text recorded',
          remediation: finding.remediation || 'No remediation recorded',
          last_seen: finding.lastSeen.toISOString()
        })),
        last_seen: asset.lastSeen.toISOString()
      }
    });
  };

  const openScanResultDrawer = (entry: { host: string; alive: boolean; hostname: string | null; openPorts: number[] }) => {
    onOpenDrawer?.({
      kind: 'packet',
      title: entry.hostname || entry.host,
      summary: 'Subnet scan result with host and port context.',
      detail: `${entry.host} • open ports: ${entry.openPorts.join(', ') || 'none'}`,
      module: 'assets',
      context: {
        host: entry.host,
        hostname: entry.hostname || 'Unknown',
        alive: entry.alive,
        open_ports: entry.openPorts,
        discovery_mode: scanDraft.mode,
        subnet: scanDraft.subnet,
        create_assets: scanDraft.createAssets
      }
    });
  };

  const handleDiscoverAsset = async () => {
    setCreating(true);
    setDiscoverError('');
    setDiscoverSuccess('');

    try {
      const created = await api.createAsset({
        name: draft.name.trim(),
        ip: draft.ip.trim(),
        type: draft.type,
        owner: draft.owner.trim() || 'Unassigned',
        location: draft.location.trim(),
        os: draft.os.trim() || 'Unknown',
        criticality: draft.criticality,
        status: 'online'
      });

      setAssets((current) => [created, ...current.filter((asset) => asset.id !== created.id)]);
      setDiscoverSuccess(`Discovered and onboarded ${created.name}.`);
      setDraft({
        name: '',
        ip: '',
        type: 'server',
        owner: '',
        location: '',
        os: '',
        criticality: 'medium'
      });
    } catch (error) {
      setDiscoverError(error instanceof Error ? error.message : 'Failed to discover asset');
    } finally {
      setCreating(false);
    }
  };

  const handleSubnetScan = async () => {
    setScanning(true);
    setScanError('');
    setScanSuccess('');
    setScanResults([]);

    try {
      const result = await api.scanAssets({
        subnet: scanDraft.subnet.trim(),
        ports: scanDraft.ports,
        mode: scanDraft.mode,
        createAssets: scanDraft.createAssets,
        owner: scanDraft.owner.trim() || 'Discovery',
        location: scanDraft.location.trim(),
        os: scanDraft.os.trim() || 'Unknown',
        criticality: scanDraft.criticality,
        type: scanDraft.type
      });

      setScanResults(result.results.filter((entry) => entry.alive));
      setScanSuccess(
        scanDraft.createAssets
          ? `Scan completed: ${result.discoveredHosts} hosts discovered and ${result.assets.length} assets created or updated.`
          : `Scan completed: ${result.discoveredHosts} hosts discovered.`
      );

      if (result.assets.length) {
        setAssets((current) => {
          const merged = new Map(current.map((asset) => [asset.ip, asset]));
          result.assets.forEach((asset) => merged.set(asset.ip, asset));
          return Array.from(merged.values());
        });
      }
    } catch (error) {
      setScanError(error instanceof Error ? error.message : 'Failed to scan subnet');
    } finally {
      setScanning(false);
    }
  };

  const handleCreateVulnerability = async () => {
    setVulnerabilitySaving(true);
    setVulnerabilityError('');
    setVulnerabilitySuccess('');

    try {
      const created = await api.createAssetVulnerability(vulnerabilityDraft.assetId, {
        title: vulnerabilityDraft.title.trim(),
        cve: vulnerabilityDraft.cve.trim() || undefined,
        severity: vulnerabilityDraft.severity,
        cvss: vulnerabilityDraft.cvss ? Number(vulnerabilityDraft.cvss) : undefined,
        source: vulnerabilityDraft.source.trim() || 'manual',
        evidence: vulnerabilityDraft.evidence.trim(),
        remediation: vulnerabilityDraft.remediation.trim()
      });
      const [assetData, findingData] = await Promise.all([api.getAssets(), api.getAssetVulnerabilities()]);
      setAssets(assetData);
      setVulnerabilities(findingData);
      setDeviations(await api.getAssetBaselineDeviations());
      setVulnerabilitySuccess(`Recorded ${created.severity} vulnerability for the selected asset.`);
      setVulnerabilityDraft({
        assetId: vulnerabilityDraft.assetId,
        title: '',
        cve: '',
        severity: 'high',
        cvss: '',
        source: 'manual',
        evidence: '',
        remediation: ''
      });
    } catch (error) {
      setVulnerabilityError(error instanceof Error ? error.message : 'Failed to record vulnerability');
    } finally {
      setVulnerabilitySaving(false);
    }
  };

  const runAutomation = async () => {
    setAutomationRunning(true);
    setAutomationMessage('');
    try {
      const result = await api.runAssetAutomation();
      const [assetData, findingData, baselineData] = await Promise.all([
        api.getAssets(),
        api.getAssetVulnerabilities(),
        api.getAssetBaselineDeviations()
      ]);
      setAssets(assetData);
      setVulnerabilities(findingData);
      setDeviations(baselineData);
      setAutomationMessage(`Automation completed: ${result.scannedAssets} assets scanned, ${result.vulnerabilitiesCreated} vulnerabilities identified, ${result.deviationsDetected} baseline deviations detected.`);
    } catch (error) {
      setAutomationMessage(error instanceof Error ? error.message : 'Automation run failed');
    } finally {
      setAutomationRunning(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Asset Fabric</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">Asset Management</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Discover, onboard, and inspect assets from a single operational view.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() => onNavigate?.('settings')}
          >
            Open settings
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-4 gap-6">
        {[
          { label: 'Total Assets', value: assets.length, icon: Cpu, module: 'dashboard' as const, detail: 'Open the command center summary.' },
          { label: 'Online', value: assets.filter(a => a.status === 'online').length, icon: Shield, module: 'integrations' as const, detail: 'Review live platform health.' },
          { label: 'Critical', value: assets.filter(a => a.criticality === 'critical').length, icon: Server, module: 'threat-intel' as const, detail: 'Jump to risk-driven intelligence.' },
          { label: 'Search', value: loading ? '...' : assets.length, icon: Search, module: 'reports' as const, detail: 'Open inventory reporting.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: stat.label,
                  summary: stat.detail,
                  detail: `Quick path to ${stat.module}.`
                })
              }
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

      <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
        <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
          <div>
            <h3 className="text-xl font-semibold text-white">Automated Vulnerability + Baseline Verification</h3>
            <p className="mt-1 text-sm text-slate-400">Scans all assets for risky exposed services and compares each asset against its learned baseline trend.</p>
          </div>
          <button
            className="inline-flex items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
            disabled={automationRunning}
            onClick={() => void runAutomation()}
          >
            <Search className="h-4 w-4" />
            {automationRunning ? 'Running automation...' : 'Run full automation'}
          </button>
        </div>
        {automationMessage && (
          <div className="rounded-2xl border border-cyan-400/20 bg-cyan-400/10 px-4 py-3 text-sm text-cyan-100">{automationMessage}</div>
        )}
        <div className="mt-4 grid gap-3 md:grid-cols-3">
          <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
            <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Open Vulnerabilities</div>
            <div className="mt-2 text-2xl font-semibold text-white">{vulnerabilities.filter((item) => item.status === 'open').length}</div>
          </div>
          <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
            <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Open Baseline Deviations</div>
            <div className="mt-2 text-2xl font-semibold text-white">{deviations.filter((item) => item.status === 'open').length}</div>
          </div>
          <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
            <div className="text-xs uppercase tracking-[0.2em] text-slate-400">Critical Deviations</div>
            <div className="mt-2 text-2xl font-semibold text-white">{deviations.filter((item) => item.severity === 'critical' && item.status === 'open').length}</div>
          </div>
        </div>
      </div>

      <div className="grid gap-6 xl:grid-cols-[0.9fr_1.1fr]">
        <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Vulnerability Intake</h3>
              <p className="mt-1 text-sm text-slate-400">Record real scanner, EDR, syslog, or analyst-validated findings.</p>
            </div>
            <Shield className="h-5 w-5 text-cyan-300" />
          </div>
          <div className="space-y-4">
            <label className="block">
              <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Asset</div>
              <select
                value={vulnerabilityDraft.assetId}
                onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, assetId: event.target.value }))}
                className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
              >
                <option value="">Select asset</option>
                {assets.map((asset) => (
                  <option key={asset.id} value={asset.id}>{asset.name} ({asset.ip})</option>
                ))}
              </select>
            </label>
            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Finding Title</div>
                <input
                  value={vulnerabilityDraft.title}
                  onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, title: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="Unpatched EDR agent / exposed service"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">CVE</div>
                <input
                  value={vulnerabilityDraft.cve}
                  onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, cve: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="CVE-2026-0000"
                />
              </label>
            </div>
            <div className="grid gap-4 sm:grid-cols-3">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Severity</div>
                <select
                  value={vulnerabilityDraft.severity}
                  onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, severity: event.target.value as AssetVulnerability['severity'] }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="critical">Critical</option>
                  <option value="high">High</option>
                  <option value="medium">Medium</option>
                  <option value="low">Low</option>
                  <option value="informational">Informational</option>
                </select>
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">CVSS</div>
                <input
                  value={vulnerabilityDraft.cvss}
                  onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, cvss: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="8.8"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Source</div>
                <input
                  value={vulnerabilityDraft.source}
                  onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, source: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="sangfor-edr"
                />
              </label>
            </div>
            <label className="block">
              <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Evidence</div>
              <textarea
                value={vulnerabilityDraft.evidence}
                onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, evidence: event.target.value }))}
                className="min-h-20 w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                placeholder="Scanner output, syslog event ID, EDR alert reference, exposed port evidence..."
              />
            </label>
            <label className="block">
              <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Remediation</div>
              <textarea
                value={vulnerabilityDraft.remediation}
                onChange={(event) => setVulnerabilityDraft((value) => ({ ...value, remediation: event.target.value }))}
                className="min-h-20 w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                placeholder="Patch, isolate, upgrade agent, close port, or accept with expiry."
              />
            </label>
            {vulnerabilityError && <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{vulnerabilityError}</div>}
            {vulnerabilitySuccess && <div className="rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{vulnerabilitySuccess}</div>}
            <button
              className="inline-flex w-full items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={vulnerabilitySaving || !vulnerabilityDraft.assetId || !vulnerabilityDraft.title.trim()}
              onClick={() => void handleCreateVulnerability()}
            >
              <Save className="h-4 w-4" />
              {vulnerabilitySaving ? 'Saving finding...' : 'Save real vulnerability finding'}
            </button>
          </div>
        </div>

        <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Detailed Vulnerabilities</h3>
              <p className="mt-1 text-sm text-slate-400">Real findings linked to inventory. Empty means no evidence has been recorded.</p>
            </div>
            <Sparkles className="h-5 w-5 text-cyan-300" />
          </div>
          <div className="space-y-3">
            {vulnerabilities.length ? vulnerabilities.slice(0, 8).map((finding) => {
              const asset = assets.find((item) => item.id === finding.assetId);
              return (
                <button
                  key={finding.id}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() => asset ? openAssetDrawer(asset) : undefined}
                >
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <div className="font-medium text-white">{finding.title}</div>
                      <div className="mt-1 text-xs text-slate-400">{asset?.name || finding.assetId} • {finding.cve || 'No CVE'} • {finding.source}</div>
                    </div>
                    <span className={`rounded-full border px-3 py-1 text-xs font-medium uppercase tracking-[0.16em] ${getSeverityColor(finding.severity)}`}>
                      {finding.severity}
                    </span>
                  </div>
                  <div className="mt-3 text-sm text-slate-300">{finding.remediation || 'No remediation text recorded yet.'}</div>
                </button>
              );
            }) : (
              <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
                No vulnerability evidence is recorded. Add findings from a real scanner, EDR alert, syslog investigation, or manual validation.
              </div>
            )}
          </div>
        </div>
      </div>

      <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
        <div className="mb-5 flex items-center justify-between">
          <div>
            <h3 className="text-xl font-semibold text-white">Baseline Deviation Findings</h3>
            <p className="mt-1 text-sm text-slate-400">Automated drift detection based on per-asset historical trend and anomaly score.</p>
          </div>
          <Sparkles className="h-5 w-5 text-cyan-300" />
        </div>
        <div className="space-y-3">
          {deviations.length ? deviations.slice(0, 8).map((deviation) => {
            const asset = assets.find((item) => item.id === deviation.assetId);
            return (
              <button
                key={deviation.id}
                className="w-full rounded-2xl border border-white/10 bg-slate-950/40 p-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => asset ? openAssetDrawer(asset) : undefined}
              >
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <div className="font-medium text-white">{asset?.name || deviation.assetId}</div>
                    <div className="mt-1 text-xs text-slate-400">{deviation.summary}</div>
                  </div>
                  <span className={`rounded-full border px-3 py-1 text-xs font-medium uppercase tracking-[0.16em] ${getSeverityColor(deviation.severity)}`}>
                    {deviation.severity}
                  </span>
                </div>
                <div className="mt-2 text-sm text-slate-300">Anomaly score {deviation.anomalyScore.toFixed(2)} • {deviation.status}</div>
              </button>
            );
          }) : (
            <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">
              No baseline deviations detected yet. Run automation to establish baseline samples and detect drift.
            </div>
          )}
        </div>
      </div>

      <div className="grid gap-6 xl:grid-cols-[0.95fr_1.05fr]">
        <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Discover Asset</h3>
              <p className="mt-1 text-sm text-slate-400">Onboard a live host or network device into inventory.</p>
            </div>
            <Sparkles className="h-5 w-5 text-cyan-300" />
          </div>

          <div className="space-y-4">
            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Name</div>
                <input
                  value={draft.name}
                  onChange={(event) => setDraft((value) => ({ ...value, name: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="host-01"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">IP Address</div>
                <input
                  value={draft.ip}
                  onChange={(event) => setDraft((value) => ({ ...value, ip: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="10.0.0.25"
                />
              </label>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Type</div>
                <select
                  value={draft.type}
                  onChange={(event) => setDraft((value) => ({ ...value, type: event.target.value as Asset['type'] }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="server">Server</option>
                  <option value="workstation">Workstation</option>
                  <option value="network">Network</option>
                  <option value="database">Database</option>
                  <option value="application">Application</option>
                  <option value="cloud">Cloud</option>
                  <option value="container">Container</option>
                </select>
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Criticality</div>
                <select
                  value={draft.criticality}
                  onChange={(event) => setDraft((value) => ({ ...value, criticality: event.target.value as Asset['criticality'] }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="critical">Critical</option>
                  <option value="high">High</option>
                  <option value="medium">Medium</option>
                  <option value="low">Low</option>
                </select>
              </label>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Owner</div>
                <input
                  value={draft.owner}
                  onChange={(event) => setDraft((value) => ({ ...value, owner: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="IT Operations"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">OS</div>
                <input
                  value={draft.os}
                  onChange={(event) => setDraft((value) => ({ ...value, os: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="Windows Server 2022"
                />
              </label>
            </div>

            <label className="block">
              <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Location</div>
              <input
                value={draft.location}
                onChange={(event) => setDraft((value) => ({ ...value, location: event.target.value }))}
                className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                placeholder="Data center A"
              />
            </label>

            {discoverError && (
              <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{discoverError}</div>
            )}
            {discoverSuccess && (
              <div className="rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{discoverSuccess}</div>
            )}

            <button
              className="inline-flex w-full items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={creating || !draft.name.trim() || !draft.ip.trim()}
              onClick={() => void handleDiscoverAsset()}
            >
              <Save className="h-4 w-4" />
              {creating ? 'Discovering...' : 'Discover asset'}
            </button>
          </div>
        </div>

        <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Discovery Guidance</h3>
              <p className="mt-1 text-sm text-slate-400">Operational truth, not fake scanning.</p>
            </div>
            <Search className="h-5 w-5 text-cyan-300" />
          </div>
          <div className="space-y-3 text-sm leading-6 text-slate-300">
            <p>
              This deployment supports both manual asset onboarding and a real subnet scan that probes live hosts over TCP before creating or updating inventory records.
            </p>
            <p>
              Use it to onboard a host from Sangfor EDR, syslog, CMDB, subnet scan results, or manual analyst confirmation.
            </p>
          </div>
        </div>

        <div className="rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl">
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Subnet Scan</h3>
              <p className="mt-1 text-sm text-slate-400">Probe a subnet for live hosts and optionally onboard them into inventory.</p>
            </div>
            <Search className="h-5 w-5 text-cyan-300" />
          </div>

          <div className="space-y-4">
            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Subnet CIDR</div>
                <input
                  value={scanDraft.subnet}
                  onChange={(event) => setScanDraft((value) => ({ ...value, subnet: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="192.168.1.0/24"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Ports</div>
                <input
                  value={scanDraft.ports}
                  onChange={(event) => setScanDraft((value) => ({ ...value, ports: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 font-mono text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="22,80,443,445,3389"
                />
              </label>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Discovery Mode</div>
                <select
                  value={scanDraft.mode}
                  onChange={(event) => setScanDraft((value) => ({ ...value, mode: event.target.value as typeof scanDraft.mode }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="hybrid">Hybrid</option>
                  <option value="icmp">ICMP ping sweep</option>
                  <option value="tcp">TCP connect scan</option>
                </select>
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Create Mode</div>
                <select
                  value={scanDraft.createAssets ? 'create' : 'dry-run'}
                  onChange={(event) => setScanDraft((value) => ({ ...value, createAssets: event.target.value === 'create' }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="create">Create / update assets</option>
                  <option value="dry-run">Dry run only</option>
                </select>
              </label>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Owner</div>
                <input
                  value={scanDraft.owner}
                  onChange={(event) => setScanDraft((value) => ({ ...value, owner: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="Discovery"
                />
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Location</div>
                <input
                  value={scanDraft.location}
                  onChange={(event) => setScanDraft((value) => ({ ...value, location: event.target.value }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                  placeholder="Office VLAN"
                />
              </label>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Asset Type</div>
                <select
                  value={scanDraft.type}
                  onChange={(event) => setScanDraft((value) => ({ ...value, type: event.target.value as Asset['type'] }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="server">Server</option>
                  <option value="workstation">Workstation</option>
                  <option value="network">Network</option>
                  <option value="database">Database</option>
                  <option value="application">Application</option>
                  <option value="cloud">Cloud</option>
                  <option value="container">Container</option>
                </select>
              </label>
              <label className="block">
                <div className="mb-2 text-xs uppercase tracking-[0.24em] text-slate-400">Criticality</div>
                <select
                  value={scanDraft.criticality}
                  onChange={(event) => setScanDraft((value) => ({ ...value, criticality: event.target.value as Asset['criticality'] }))}
                  className="w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-sm text-white outline-none transition focus:border-cyan-400/40"
                >
                  <option value="critical">Critical</option>
                  <option value="high">High</option>
                  <option value="medium">Medium</option>
                  <option value="low">Low</option>
                </select>
              </label>
            </div>

            {scanError && (
              <div className="rounded-2xl border border-rose-400/20 bg-rose-400/10 px-4 py-3 text-sm text-rose-100">{scanError}</div>
            )}
            {scanSuccess && (
              <div className="rounded-2xl border border-emerald-400/20 bg-emerald-400/10 px-4 py-3 text-sm text-emerald-100">{scanSuccess}</div>
            )}

            <button
              className="inline-flex w-full items-center justify-center gap-2 rounded-2xl bg-cyan-500 px-4 py-3 font-medium text-slate-950 transition hover:bg-cyan-400 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={scanning || !scanDraft.subnet.trim()}
              onClick={() => void handleSubnetScan()}
            >
              <Search className="h-4 w-4" />
              {scanning ? 'Scanning...' : 'Scan subnet'}
            </button>

            {scanResults.length > 0 && (
              <div className="rounded-2xl border border-white/10 bg-slate-950/40 p-4">
                <div className="mb-3 text-xs uppercase tracking-[0.24em] text-slate-400">Discovered hosts</div>
                <div className="space-y-2">
                  {scanResults.map((entry) => (
                    <button
                      key={entry.host}
                      className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-white/[0.04] px-4 py-3 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                      onClick={() => openScanResultDrawer(entry)}
                    >
                      <div>
                        <div className="font-medium text-white">{entry.hostname || entry.host}</div>
                        <div className="text-xs text-slate-400">{entry.host}</div>
                      </div>
                      <div className="text-xs uppercase tracking-[0.18em] text-cyan-200">
                        {entry.openPorts.length ? `Ports ${entry.openPorts.join(', ')}` : 'Alive'}
                      </div>
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>
      </div>

      <div className="bg-gray-800 rounded-lg p-6 border border-gray-700">
        <h3 className="text-xl font-semibold text-white mb-6">Asset Inventory</h3>

        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b border-gray-700">
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Asset Name</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Type</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">IP Address</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Status</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Risk Score</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Criticality</th>
                <th className="text-left py-3 px-4 text-gray-400 font-medium">Vulnerabilities</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={7} className="text-center py-8 text-gray-400">Loading assets...</td>
                </tr>
              ) : assets.length === 0 ? (
                <tr>
                  <td colSpan={7} className="text-center py-8 text-gray-400">No assets found</td>
                </tr>
              ) : (
                assets.map((asset) => (
                  <tr
                    key={asset.id}
                    className="cursor-pointer border-b border-gray-700/50 hover:bg-white/5"
                    onClick={() => openAssetDrawer(asset)}
                  >
                    <td className="py-3 px-4">
                      <div className="flex items-center space-x-2">
                        {asset.type === 'server' && <Server className="w-4 h-4 text-blue-500" />}
                        {asset.type === 'workstation' && <Monitor className="w-4 h-4 text-green-500" />}
                        {asset.type === 'database' && <Database className="w-4 h-4 text-purple-500" />}
                        <span className="text-white font-semibold">{asset.name}</span>
                      </div>
                    </td>
                    <td className="py-3 px-4 text-white capitalize">{asset.type}</td>
                    <td className="py-3 px-4 font-mono text-white">{asset.ip}</td>
                    <td className="py-3 px-4">
                      <span className={`px-3 py-1 rounded-full text-sm font-medium capitalize ${getStatusColor(asset.status)}`}>
                        {asset.status}
                      </span>
                    </td>
                    <td className="py-3 px-4 text-white">{asset.riskScore}</td>
                    <td className="py-3 px-4 text-white capitalize">{asset.criticality}</td>
                    <td className="py-3 px-4">
                      <div className="flex flex-wrap gap-2">
                        {vulnerabilitiesForAsset(asset.id).length ? vulnerabilitiesForAsset(asset.id).slice(0, 3).map((finding) => (
                          <span key={finding.id} className={`rounded-full border px-2 py-1 text-xs font-medium ${getSeverityColor(finding.severity)}`}>
                            {finding.severity}
                          </span>
                        )) : (
                          <span className="text-sm text-slate-400">No findings</span>
                        )}
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
