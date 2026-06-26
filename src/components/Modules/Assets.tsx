import { useEffect, useState } from 'react';
import { Cpu, Server, Monitor, Database, Shield, Search, Save } from 'lucide-react';
import { api } from '../../services/api';
import type { Asset, AssetBaselineDeviation, AssetVulnerability, ShellProps } from '../../types';

function statusDot(status: string) {
  return status === 'online' ? 'bg-emerald-400' : status === 'compromised' ? 'bg-soc-red' : status === 'offline' ? 'bg-soc-border-light' : 'bg-soc-amber';
}

function SeverityBadge({ severity }: { severity: string }) {
  const cls = severity === 'critical'
    ? 'border-soc-red/30 bg-soc-red/10 text-soc-red'
    : severity === 'high'
      ? 'border-soc-amber/30 bg-soc-amber/10 text-soc-amber'
      : severity === 'medium'
        ? 'border-soc-blue/30 bg-soc-blue/10 text-soc-blue'
        : 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400';
  return <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider ${cls}`}>{severity}</span>;
}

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
    name: '', ip: '', type: 'server' as Asset['type'], owner: '',
    location: '', os: '', criticality: 'medium' as Asset['criticality']
  });
  const [scanDraft, setScanDraft] = useState({
    subnet: '192.168.1.0/24', ports: '22,80,443,445,3389',
    mode: 'hybrid' as 'tcp' | 'icmp' | 'hybrid', createAssets: true,
    owner: 'Discovery', location: '', os: 'Unknown',
    criticality: 'medium' as Asset['criticality'], type: 'server' as Asset['type']
  });
  const [vulnerabilityDraft, setVulnerabilityDraft] = useState({
    assetId: '', title: '', cve: '', severity: 'high' as AssetVulnerability['severity'],
    cvss: '', source: 'manual', evidence: '', remediation: ''
  });

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [data, findingData, baselineData] = await Promise.all([
          api.getAssets(), api.getAssetVulnerabilities(), api.getAssetBaselineDeviations()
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

  const vulnerabilitiesForAsset = (assetId: string) => vulnerabilities.filter((f) => f.assetId === assetId);

  const openAssetDrawer = (asset: Asset) => {
    const findings = vulnerabilitiesForAsset(asset.id);
    onOpenDrawer?.({
      kind: 'packet', title: asset.name,
      summary: findings.length
        ? `${findings.length} vulnerability findings recorded.`
        : 'No vulnerability findings recorded yet.',
      detail: `${asset.ip} · ${asset.owner} · ${asset.os}`,
      module: 'assets',
      context: {
        asset_id: asset.id, asset_name: asset.name, ip_address: asset.ip,
        status: asset.status, risk_score: asset.riskScore, criticality: asset.criticality,
        owner: asset.owner, location: asset.location, operating_system: asset.os,
        vulnerabilities: asset.vulnerabilities,
        vulnerability_findings: findings.map((f) => ({
          cve: f.cve || 'N/A', title: f.title, severity: f.severity, cvss: f.cvss || 'N/A',
          status: f.status, source: f.source, evidence: f.evidence || '',
          remediation: f.remediation || '', last_seen: f.lastSeen.toISOString()
        })),
        last_seen: asset.lastSeen.toISOString()
      }
    });
  };

  const openScanResultDrawer = (entry: { host: string; alive: boolean; hostname: string | null; openPorts: number[] }) => {
    onOpenDrawer?.({
      kind: 'packet', title: entry.hostname || entry.host,
      summary: 'Subnet scan result with host and port context.',
      detail: `${entry.host} · ports: ${entry.openPorts.join(', ') || 'none'}`,
      module: 'assets',
      context: {
        host: entry.host, hostname: entry.hostname || 'Unknown', alive: entry.alive,
        open_ports: entry.openPorts, discovery_mode: scanDraft.mode,
        subnet: scanDraft.subnet, create_assets: scanDraft.createAssets
      }
    });
  };

  const handleDiscoverAsset = async () => {
    setCreating(true); setDiscoverError(''); setDiscoverSuccess('');
    try {
      const created = await api.createAsset({
        name: draft.name.trim(), ip: draft.ip.trim(), type: draft.type,
        owner: draft.owner.trim() || 'Unassigned', location: draft.location.trim(),
        os: draft.os.trim() || 'Unknown', criticality: draft.criticality, status: 'online'
      });
      setAssets((c) => [created, ...c.filter((a) => a.id !== created.id)]);
      setDiscoverSuccess(`Discovered and onboarded ${created.name}.`);
      setDraft({ name: '', ip: '', type: 'server', owner: '', location: '', os: '', criticality: 'medium' });
    } catch (error) {
      setDiscoverError(error instanceof Error ? error.message : 'Failed to discover asset');
    } finally {
      setCreating(false);
    }
  };

  const handleSubnetScan = async () => {
    setScanning(true); setScanError(''); setScanSuccess(''); setScanResults([]);
    try {
      const result = await api.scanAssets({
        subnet: scanDraft.subnet.trim(), ports: scanDraft.ports, mode: scanDraft.mode,
        createAssets: scanDraft.createAssets, owner: scanDraft.owner.trim() || 'Discovery',
        location: scanDraft.location.trim(), os: scanDraft.os.trim() || 'Unknown',
        criticality: scanDraft.criticality, type: scanDraft.type
      });
      setScanResults(result.results.filter((e) => e.alive));
      setScanSuccess(scanDraft.createAssets
        ? `Scan completed: ${result.discoveredHosts} hosts, ${result.assets.length} assets created.`
        : `Scan completed: ${result.discoveredHosts} hosts discovered.`);
      if (result.assets.length) {
        setAssets((c) => {
          const merged = new Map(c.map((a) => [a.ip, a]));
          result.assets.forEach((a) => merged.set(a.ip, a));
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
    setVulnerabilitySaving(true); setVulnerabilityError(''); setVulnerabilitySuccess('');
    try {
      const created = await api.createAssetVulnerability(vulnerabilityDraft.assetId, {
        title: vulnerabilityDraft.title.trim(), cve: vulnerabilityDraft.cve.trim() || undefined,
        severity: vulnerabilityDraft.severity, cvss: vulnerabilityDraft.cvss ? Number(vulnerabilityDraft.cvss) : undefined,
        source: vulnerabilityDraft.source.trim() || 'manual',
        evidence: vulnerabilityDraft.evidence.trim(), remediation: vulnerabilityDraft.remediation.trim()
      });
      const [assetData, findingData] = await Promise.all([api.getAssets(), api.getAssetVulnerabilities()]);
      setAssets(assetData); setVulnerabilities(findingData);
      setDeviations(await api.getAssetBaselineDeviations());
      setVulnerabilitySuccess(`Recorded ${created.severity} vulnerability.`);
      setVulnerabilityDraft((c) => ({ ...c, title: '', cve: '', cvss: '', evidence: '', remediation: '' }));
    } catch (error) {
      setVulnerabilityError(error instanceof Error ? error.message : 'Failed to record vulnerability');
    } finally {
      setVulnerabilitySaving(false);
    }
  };

  const runAutomation = async () => {
    setAutomationRunning(true); setAutomationMessage('');
    try {
      const result = await api.runAssetAutomation();
      const [assetData, findingData, baselineData] = await Promise.all([
        api.getAssets(), api.getAssetVulnerabilities(), api.getAssetBaselineDeviations()
      ]);
      setAssets(assetData); setVulnerabilities(findingData); setDeviations(baselineData);
      setAutomationMessage(`Automation: ${result.scannedAssets} scanned, ${result.vulnerabilitiesCreated} vulns, ${result.deviationsDetected} deviations.`);
    } catch (error) {
      setAutomationMessage(error instanceof Error ? error.message : 'Automation run failed');
    } finally {
      setAutomationRunning(false);
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';
  const inputCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const selectCls = 'h-9 w-full rounded-lg border border-soc-border bg-soc-surface px-3 text-sm text-soc-text outline-none transition focus:border-soc-blue/60';
  const labelCls = 'text-[10px] font-semibold uppercase tracking-widest text-soc-border-light';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">Assets & Endpoints</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Discover, onboard, and inspect assets from a single operational view.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg border border-soc-border bg-soc-container px-3 text-xs font-medium text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
          onClick={() => onNavigate?.('settings')}
        >Settings</button>
      </div>

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total Assets', value: assets.length, icon: Cpu, accent: 'text-soc-blue' },
          { label: 'Online', value: assets.filter((a) => a.status === 'online').length, icon: Shield, accent: 'text-emerald-400' },
          { label: 'Critical', value: assets.filter((a) => a.criticality === 'critical').length, icon: Server, accent: 'text-soc-red' },
          { label: 'Open Vulns', value: vulnerabilities.filter((v) => v.status === 'open').length, icon: Search, accent: 'text-soc-amber' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <div key={stat.label} className={`${card} p-4`}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </div>
          );
        })}
      </div>

      {/* Automation banner */}
      <div className={`${card} p-4`}>
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <div className="text-sm font-semibold text-soc-text">Automated Vulnerability + Baseline Verification</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Scans all assets for risky exposed services and compares against learned baseline trends.</div>
          </div>
          <button
            className="flex h-9 items-center gap-1.5 rounded-lg bg-soc-blue px-4 text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
            disabled={automationRunning}
            onClick={() => void runAutomation()}
          >
            <Search className="h-3.5 w-3.5" />
            {automationRunning ? 'Running…' : 'Run full automation'}
          </button>
        </div>
        {automationMessage && (
          <div className="mt-3 rounded-lg border border-soc-blue/20 bg-soc-blue/5 px-3 py-2 text-sm text-soc-blue">{automationMessage}</div>
        )}
        <div className="mt-3 grid gap-2 md:grid-cols-3">
          {[
            { label: 'Open Vulnerabilities', value: vulnerabilities.filter((v) => v.status === 'open').length },
            { label: 'Open Deviations', value: deviations.filter((d) => d.status === 'open').length },
            { label: 'Critical Deviations', value: deviations.filter((d) => d.severity === 'critical' && d.status === 'open').length }
          ].map((s) => (
            <div key={s.label} className="rounded-lg border border-soc-border bg-soc-surface p-3">
              <div className="text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{s.label}</div>
              <div className="mt-1 text-xl font-semibold text-soc-text">{s.value}</div>
            </div>
          ))}
        </div>
      </div>

      {/* Asset inventory table */}
      <div className={`${card} overflow-hidden`}>
        <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
          <div>
            <div className="text-sm font-semibold text-soc-text">Asset Inventory</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Click a row to inspect risk posture and vulnerabilities</div>
          </div>
          <span className="rounded border border-soc-border bg-soc-surface px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wider text-soc-text-dim">{assets.length} assets</span>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b border-soc-border">
                {['Asset', 'Type', 'IP Address', 'Status', 'Risk', 'Criticality', 'Findings'].map((h) => (
                  <th key={h} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={7} className="px-4 py-8 text-center text-sm text-soc-border-light">Loading assets…</td></tr>
              ) : assets.length === 0 ? (
                <tr><td colSpan={7} className="px-4 py-8 text-center text-sm text-soc-border-light">No assets found. Discover or scan to onboard hosts.</td></tr>
              ) : (
                assets.map((asset) => {
                  const findings = vulnerabilitiesForAsset(asset.id);
                  return (
                    <tr
                      key={asset.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => openAssetDrawer(asset)}
                    >
                      <td className="px-4 py-2">
                        <div className="flex items-center gap-2">
                          {asset.type === 'server' && <Server className="h-3.5 w-3.5 shrink-0 text-soc-blue" />}
                          {asset.type === 'workstation' && <Monitor className="h-3.5 w-3.5 shrink-0 text-emerald-400" />}
                          {asset.type === 'database' && <Database className="h-3.5 w-3.5 shrink-0 text-violet-400" />}
                          {!['server', 'workstation', 'database'].includes(asset.type) && <Cpu className="h-3.5 w-3.5 shrink-0 text-soc-text-dim" />}
                          <span className="text-sm font-semibold text-soc-text">{asset.name}</span>
                        </div>
                      </td>
                      <td className="px-4 py-2 text-xs capitalize text-soc-text-dim">{asset.type}</td>
                      <td className="px-4 py-2"><span className="font-soc-mono text-xs text-soc-text">{asset.ip}</span></td>
                      <td className="px-4 py-2">
                        <div className="flex items-center gap-1.5">
                          <span className={`h-2 w-2 rounded-full ${statusDot(asset.status)}`} />
                          <span className="text-xs capitalize text-soc-text-dim">{asset.status}</span>
                        </div>
                      </td>
                      <td className="px-4 py-2">
                        <div className="flex items-center gap-1.5">
                          <div className="h-1.5 w-16 overflow-hidden rounded-full bg-soc-border/40">
                            <div
                              className={`h-full rounded-full ${asset.riskScore >= 80 ? 'bg-soc-red' : asset.riskScore >= 50 ? 'bg-soc-amber' : 'bg-soc-blue'}`}
                              style={{ width: `${asset.riskScore}%` }}
                            />
                          </div>
                          <span className="text-xs text-soc-text-dim">{asset.riskScore}</span>
                        </div>
                      </td>
                      <td className="px-4 py-2"><SeverityBadge severity={asset.criticality} /></td>
                      <td className="px-4 py-2">
                        {findings.length === 0 ? (
                          <span className="text-xs text-soc-border-light">None</span>
                        ) : (
                          <div className="flex gap-1">
                            {findings.slice(0, 3).map((f) => <SeverityBadge key={f.id} severity={f.severity} />)}
                            {findings.length > 3 && <span className="text-xs text-soc-border-light">+{findings.length - 3}</span>}
                          </div>
                        )}
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Vulnerability findings + deviations */}
      <div className="grid gap-4 xl:grid-cols-2">
        {/* Vulnerability intake */}
        <div className={`${card} p-4`}>
          <div className="mb-3 flex items-center justify-between">
            <div>
              <div className="text-sm font-semibold text-soc-text">Vulnerability Intake</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Record scanner, EDR, syslog, or analyst-validated findings</div>
            </div>
            <Shield className="h-4 w-4 text-soc-blue" />
          </div>
          <div className="space-y-3">
            <label className="block space-y-1">
              <span className={labelCls}>Asset</span>
              <select className={selectCls} value={vulnerabilityDraft.assetId} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, assetId: e.target.value }))}>
                <option value="">Select asset</option>
                {assets.map((a) => <option key={a.id} value={a.id}>{a.name} ({a.ip})</option>)}
              </select>
            </label>
            <div className="grid gap-2 sm:grid-cols-2">
              <label className="space-y-1">
                <span className={labelCls}>Finding title</span>
                <input className={inputCls} value={vulnerabilityDraft.title} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, title: e.target.value }))} placeholder="Unpatched agent" />
              </label>
              <label className="space-y-1">
                <span className={labelCls}>CVE</span>
                <input className={`${inputCls} font-soc-mono`} value={vulnerabilityDraft.cve} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, cve: e.target.value }))} placeholder="CVE-2026-0000" />
              </label>
              <label className="space-y-1">
                <span className={labelCls}>Severity</span>
                <select className={selectCls} value={vulnerabilityDraft.severity} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, severity: e.target.value as AssetVulnerability['severity'] }))}>
                  {['critical', 'high', 'medium', 'low', 'informational'].map((s) => <option key={s} value={s}>{s}</option>)}
                </select>
              </label>
              <label className="space-y-1">
                <span className={labelCls}>CVSS</span>
                <input className={inputCls} value={vulnerabilityDraft.cvss} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, cvss: e.target.value }))} placeholder="8.8" />
              </label>
            </div>
            <label className="space-y-1">
              <span className={labelCls}>Evidence</span>
              <textarea className="min-h-16 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60" value={vulnerabilityDraft.evidence} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, evidence: e.target.value }))} placeholder="Scanner output, syslog event, EDR alert…" />
            </label>
            <label className="space-y-1">
              <span className={labelCls}>Remediation</span>
              <textarea className="min-h-16 w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text outline-none transition focus:border-soc-blue/60" value={vulnerabilityDraft.remediation} onChange={(e) => setVulnerabilityDraft((v) => ({ ...v, remediation: e.target.value }))} placeholder="Patch, isolate, upgrade agent…" />
            </label>
            {vulnerabilityError && <div className="rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{vulnerabilityError}</div>}
            {vulnerabilitySuccess && <div className="rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{vulnerabilitySuccess}</div>}
            <button
              className="flex h-9 w-full items-center justify-center gap-1.5 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={vulnerabilitySaving || !vulnerabilityDraft.assetId || !vulnerabilityDraft.title.trim()}
              onClick={() => void handleCreateVulnerability()}
            >
              <Save className="h-3.5 w-3.5" />
              {vulnerabilitySaving ? 'Saving…' : 'Save vulnerability finding'}
            </button>
          </div>
        </div>

        {/* Detailed findings */}
        <div className={`${card} p-4`}>
          <div className="mb-3">
            <div className="text-sm font-semibold text-soc-text">Detailed Vulnerabilities</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Real findings linked to inventory</div>
          </div>
          {vulnerabilities.length === 0 ? (
            <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
              No findings recorded. Add findings from scanner, EDR, or syslog.
            </div>
          ) : (
            <div className="space-y-2">
              {vulnerabilities.slice(0, 8).map((finding) => {
                const asset = assets.find((a) => a.id === finding.assetId);
                return (
                  <button
                    key={finding.id}
                    className="w-full rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                    onClick={() => asset ? openAssetDrawer(asset) : undefined}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <div className="min-w-0">
                        <div className="truncate text-sm font-medium text-soc-text">{finding.title}</div>
                        <div className="mt-0.5 text-[11px] text-soc-text-dim">{asset?.name || finding.assetId} · {finding.cve || 'No CVE'}</div>
                      </div>
                      <SeverityBadge severity={finding.severity} />
                    </div>
                    {finding.remediation && <div className="mt-1.5 text-xs text-soc-text-dim">{finding.remediation}</div>}
                  </button>
                );
              })}
            </div>
          )}
        </div>
      </div>

      {/* Baseline deviations */}
      <div className={`${card} p-4`}>
        <div className="mb-3">
          <div className="text-sm font-semibold text-soc-text">Baseline Deviation Findings</div>
          <div className="mt-0.5 text-xs text-soc-text-dim">Automated drift detection based on per-asset historical trend and anomaly score</div>
        </div>
        {deviations.length === 0 ? (
          <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">
            No deviations detected. Run automation to establish baseline samples.
          </div>
        ) : (
          <div className="grid gap-2 sm:grid-cols-2 xl:grid-cols-4">
            {deviations.slice(0, 8).map((deviation) => {
              const asset = assets.find((a) => a.id === deviation.assetId);
              return (
                <button
                  key={deviation.id}
                  className="rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                  onClick={() => asset ? openAssetDrawer(asset) : undefined}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="truncate text-sm font-medium text-soc-text">{asset?.name || deviation.assetId}</span>
                    <SeverityBadge severity={deviation.severity} />
                  </div>
                  <div className="mt-1 text-xs text-soc-text-dim">{deviation.summary}</div>
                  <div className="mt-1 font-soc-mono text-[10px] text-soc-border-light">anomaly {deviation.anomalyScore.toFixed(2)}</div>
                </button>
              );
            })}
          </div>
        )}
      </div>

      {/* Discover + Scan */}
      <div className="grid gap-4 xl:grid-cols-[0.9fr_1.1fr]">
        {/* Discover asset form */}
        <div className={`${card} p-4`}>
          <div className="mb-3">
            <div className="text-sm font-semibold text-soc-text">Discover Asset</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Onboard a live host or network device</div>
          </div>
          <div className="space-y-3">
            <div className="grid gap-2 sm:grid-cols-2">
              <label className="space-y-1"><span className={labelCls}>Name</span><input className={inputCls} value={draft.name} onChange={(e) => setDraft((v) => ({ ...v, name: e.target.value }))} placeholder="host-01" /></label>
              <label className="space-y-1"><span className={labelCls}>IP Address</span><input className={`${inputCls} font-soc-mono`} value={draft.ip} onChange={(e) => setDraft((v) => ({ ...v, ip: e.target.value }))} placeholder="10.0.0.25" /></label>
              <label className="space-y-1">
                <span className={labelCls}>Type</span>
                <select className={selectCls} value={draft.type} onChange={(e) => setDraft((v) => ({ ...v, type: e.target.value as Asset['type'] }))}>
                  {['server', 'workstation', 'network', 'database', 'application', 'cloud', 'container'].map((t) => <option key={t} value={t}>{t}</option>)}
                </select>
              </label>
              <label className="space-y-1">
                <span className={labelCls}>Criticality</span>
                <select className={selectCls} value={draft.criticality} onChange={(e) => setDraft((v) => ({ ...v, criticality: e.target.value as Asset['criticality'] }))}>
                  {['critical', 'high', 'medium', 'low'].map((c) => <option key={c} value={c}>{c}</option>)}
                </select>
              </label>
              <label className="space-y-1"><span className={labelCls}>Owner</span><input className={inputCls} value={draft.owner} onChange={(e) => setDraft((v) => ({ ...v, owner: e.target.value }))} placeholder="IT Operations" /></label>
              <label className="space-y-1"><span className={labelCls}>OS</span><input className={inputCls} value={draft.os} onChange={(e) => setDraft((v) => ({ ...v, os: e.target.value }))} placeholder="Windows Server 2022" /></label>
            </div>
            <label className="space-y-1"><span className={labelCls}>Location</span><input className={inputCls} value={draft.location} onChange={(e) => setDraft((v) => ({ ...v, location: e.target.value }))} placeholder="Data center A" /></label>
            {discoverError && <div className="rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{discoverError}</div>}
            {discoverSuccess && <div className="rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{discoverSuccess}</div>}
            <button
              className="flex h-9 w-full items-center justify-center gap-1.5 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={creating || !draft.name.trim() || !draft.ip.trim()}
              onClick={() => void handleDiscoverAsset()}
            >
              <Save className="h-3.5 w-3.5" />
              {creating ? 'Discovering…' : 'Discover asset'}
            </button>
          </div>
        </div>

        {/* Subnet scan */}
        <div className={`${card} p-4`}>
          <div className="mb-3">
            <div className="text-sm font-semibold text-soc-text">Subnet Scan</div>
            <div className="mt-0.5 text-xs text-soc-text-dim">Probe a subnet for live hosts and optionally onboard them</div>
          </div>
          <div className="space-y-3">
            <div className="grid gap-2 sm:grid-cols-2">
              <label className="space-y-1"><span className={labelCls}>Subnet CIDR</span><input className={`${inputCls} font-soc-mono`} value={scanDraft.subnet} onChange={(e) => setScanDraft((v) => ({ ...v, subnet: e.target.value }))} placeholder="192.168.1.0/24" /></label>
              <label className="space-y-1"><span className={labelCls}>Ports</span><input className={`${inputCls} font-soc-mono`} value={scanDraft.ports} onChange={(e) => setScanDraft((v) => ({ ...v, ports: e.target.value }))} placeholder="22,80,443" /></label>
              <label className="space-y-1">
                <span className={labelCls}>Discovery mode</span>
                <select className={selectCls} value={scanDraft.mode} onChange={(e) => setScanDraft((v) => ({ ...v, mode: e.target.value as typeof scanDraft.mode }))}>
                  <option value="hybrid">Hybrid</option>
                  <option value="icmp">ICMP ping sweep</option>
                  <option value="tcp">TCP connect scan</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className={labelCls}>Create mode</span>
                <select className={selectCls} value={scanDraft.createAssets ? 'create' : 'dry-run'} onChange={(e) => setScanDraft((v) => ({ ...v, createAssets: e.target.value === 'create' }))}>
                  <option value="create">Create / update assets</option>
                  <option value="dry-run">Dry run only</option>
                </select>
              </label>
              <label className="space-y-1"><span className={labelCls}>Owner</span><input className={inputCls} value={scanDraft.owner} onChange={(e) => setScanDraft((v) => ({ ...v, owner: e.target.value }))} placeholder="Discovery" /></label>
              <label className="space-y-1"><span className={labelCls}>Location</span><input className={inputCls} value={scanDraft.location} onChange={(e) => setScanDraft((v) => ({ ...v, location: e.target.value }))} placeholder="Office VLAN" /></label>
            </div>
            {scanError && <div className="rounded-lg border border-soc-red/20 bg-soc-red/5 px-3 py-2 text-sm text-soc-red">{scanError}</div>}
            {scanSuccess && <div className="rounded-lg border border-emerald-400/20 bg-emerald-400/5 px-3 py-2 text-sm text-emerald-400">{scanSuccess}</div>}
            <button
              className="flex h-9 w-full items-center justify-center gap-1.5 rounded-lg bg-soc-blue text-sm font-semibold text-soc-base transition hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-60"
              disabled={scanning || !scanDraft.subnet.trim()}
              onClick={() => void handleSubnetScan()}
            >
              <Search className="h-3.5 w-3.5" />
              {scanning ? 'Scanning…' : 'Scan subnet'}
            </button>
            {scanResults.length > 0 && (
              <div className="rounded-lg border border-soc-border bg-soc-surface p-3">
                <div className="mb-2 text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">Discovered hosts</div>
                <div className="space-y-1.5">
                  {scanResults.map((entry) => (
                    <button
                      key={entry.host}
                      className="flex w-full items-center justify-between rounded-lg border border-soc-border bg-soc-container px-3 py-2 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                      onClick={() => openScanResultDrawer(entry)}
                    >
                      <div>
                        <div className="text-sm font-medium text-soc-text">{entry.hostname || entry.host}</div>
                        <div className="font-soc-mono text-[10px] text-soc-text-dim">{entry.host}</div>
                      </div>
                      <span className="text-[11px] font-semibold text-soc-blue">{entry.openPorts.length ? `Ports ${entry.openPorts.join(', ')}` : 'Alive'}</span>
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
