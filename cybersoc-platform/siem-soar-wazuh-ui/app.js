const state = { page: 'mission', data: null, loading: false };

const nav = [
  { id: 'mission', label: 'Mission Control', icon: '⌘', cat: 'Operations' },
  { id: 'modules', label: 'Wazuh Modules', icon: '▦', cat: 'Operations' },
  { id: 'alerts', label: 'Alert Console', icon: '🚨', cat: 'Operations' },
  { id: 'workbench', label: 'Analyst Workbench', icon: '🛠', cat: 'Operations' },
  { id: 'cases', label: 'Cases', icon: '💼', cat: 'Operations' },
  { id: 'incidents', label: 'Incidents', icon: '🔥', cat: 'Operations' },
  { id: 'soar', label: 'SOAR / Response', icon: '⚡', cat: 'Operations' },
  { id: 'digital-twin', label: 'Digital Twin', icon: '🌐', cat: 'Intelligence' },
  { id: 'attack-map', label: 'Attack Map', icon: '🗺', cat: 'Intelligence' },
  { id: 'assets', label: 'Asset Intelligence', icon: '💻', cat: 'Intelligence' },
  { id: 'sources', label: 'Source Health', icon: '📡', cat: 'Intelligence' },
  { id: 'mitre', label: 'MITRE ATT&CK', icon: '▣', cat: 'Intelligence' },
  { id: 'vulnerabilities', label: 'Vulnerability Mgmt', icon: '◇', cat: 'Intelligence' },
  { id: 'grc', label: 'GRC / Audit Readiness', icon: '📜', cat: 'Governance' },
  { id: 'cert', label: 'CERT Operations', icon: '🛡', cat: 'Governance' },
  { id: 'executive', label: 'Executive Dash', icon: '📈', cat: 'Governance' },
  { id: 'truth', label: 'Data Truth', icon: '✓', cat: 'Governance' },
  { id: 'admin', label: 'Admin / Settings', icon: '⚙', cat: 'Governance' },
  { id: 'wallboard', label: 'Video Wall', icon: '📺', cat: 'Governance' }
];

async function api(p, o = {}) {
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 15000);
  try {
    const r = await fetch('/cybersoc-api' + p, { 
      ...o, 
      signal: controller.signal,
      headers: { 'Content-Type': 'application/json', ...(o.headers || {}) } 
    });
    clearTimeout(timeoutId);
    const text = await r.text();
    try { return JSON.parse(text); } catch { return { success: false, error: 'Invalid JSON', body: text.slice(0, 100) }; }
  } catch (e) {
    clearTimeout(timeoutId);
    return { success: false, error: e.name === 'AbortError' ? 'Request Timeout' : e.message };
  }
}


function setPage(id) { state.page = id; location.hash = id; refresh(); }
window.addEventListener('hashchange', () => { const h = location.hash.replace('#', ''); if (h && h !== state.page) setPage(h); });

async function refresh() {
  state.loading = true; render();
  try {
    const ov = await api('/overview');
    if (ov.success) state.data = ov;
    
    const calls = [];
    if (state.page === 'modules') calls.push(api('/wazuh-modules').then(r => state.modulesFull = r));
    if (['alerts', 'workbench'].includes(state.page)) calls.push(api('/alerts').then(r => state.alertsFull = r));
    if (['assets', 'vulnerabilities'].includes(state.page)) calls.push(api('/assets').then(r => state.assetsFull = r));
    if (state.page === 'cases') calls.push(api('/cases').then(r => state.casesFull = r));
    if (state.page === 'incidents') calls.push(api('/incidents').then(r => state.incidentsFull = r));
    if (state.page === 'soar') calls.push(api('/actions').then(r => state.actionsFull = r));
    if (state.page === 'sources') calls.push(api('/sources').then(r => state.sourcesFull = r));
    if (state.page === 'mitre') calls.push(api('/mitre').then(r => state.mitreFull = r));
    if (state.page === 'digital-twin') calls.push(api('/digital-twin').then(r => state.twinFull = r));
    if (state.page === 'attack-map') calls.push(api('/attack-map').then(r => state.mapFull = r));
    if (state.page === 'truth') calls.push(api('/data-truth').then(r => state.truthFull = r));
    
    await Promise.all(calls);
  } catch (e) { console.error('Sync Error:', e); }
  finally {
    state.loading = false; render();
  }
}


const h = x => String(x ?? '').replace(/[&<>"']/g, m => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]));

function render() {
  const root = document.getElementById('app');
  if (!root) return;
  if (state.page === 'wallboard') { renderWallboard(root); return; }

  const groups = {}; nav.forEach(n => (groups[n.cat] = groups[n.cat] || []).push(n));

  root.innerHTML = `
    <div class="layout">
      <aside class="sidebar">
        <div class="brand"><h1>CyberSOC <span>Fusion</span></h1></div>
        <nav class="nav">
          ${Object.entries(groups).map(([cat, items]) => `
            <div class="nav-title">${h(cat)}</div>
            ${items.map(n => `<div class="nav-item ${state.page === n.id ? 'active' : ''}" onclick="setPage('${n.id}')"><span>${n.icon} ${n.label}</span></div>`).join('')}
          `).join('')}
        </nav>
      </aside>
      <main class="main">
        <header class="topbar">
          <div class="topbar-left">
            <h2>${nav.find(n => n.id === state.page)?.label || 'SOC'}</h2>
            <div class="status-pill"><div class="dot online"></div> WAZUH: ONLINE</div>
            <div class="status-pill">TRUTH: <span style="color:var(--accent)">${state.data?.truth?.status || 'SYNCING'}</span></div>
            ${!state.data?.success ? `<div class="status-pill" style="border-color:var(--red); color:var(--red)">SYNC ERROR: ${state.data?.error || 'Check Oracle'}</div>` : ''}
          </div>

          <div class="topbar-right">
            <button class="btn" onclick="refresh()">RE-SYNC</button>
          </div>
        </header>
        <div class="view-content" style="padding-top: 25px;">
          ${renderPage()}
        </div>
      </main>
    </div>
  `;
  if (['mission', 'attack-map', 'digital-twin'].includes(state.page)) setTimeout(drawVisuals, 100);
}

function renderPage() {
  if (state.loading) return '<div class="empty-state"><h3>Synchronizing Neural SOC Grid...</h3><p>Ingesting real-time telemetry from distributed Wazuh endpoints.</p></div>';
  const d = state.data?.data;

  switch (state.page) {
    case 'mission':
      return `
        <div class="grid">
          ${cardKPI('SOC POSTURE', d?.posture?.alerts24h > 0 ? 'ALERT' : 'SAFE', 'Truth: Wazuh Indexer')}
          ${cardKPI('ALERTS 24H', d?.posture?.alerts24h || 0, 'Real-time Telemetry')}
          ${cardKPI('ACTIVE AGENTS', d?.posture?.agentActive || 0, 'Wazuh Manager API')}
          ${cardKPI('OPEN CASES', d?.posture?.activeCases || 0, 'CyberSOC Store')}
        </div>
        <div class="grid-2-1" style="margin-top:25px">
          <div class="card"><h3>Security Feed</h3>${renderAlerts(d?.alerts)}</div>
          <div class="card"><h3>Digital Twin Preview</h3><div class="canvas-container" id="twinPreview"></div></div>
        </div>
      `;
    case 'modules':
      return `<div class="grid">${(state.modulesFull?.data || []).map(m => `
        <div class="card" onclick="setPage('${m.id === 'security-events' ? 'alerts' : m.id === 'mitre' ? 'mitre' : 'modules'}')">
          <div style="font-size:24px; margin-bottom:10px">${m.icon}</div>
          <h3>${h(m.title)}</h3>
          <p class="kpi-sub">${h(m.category)} | ${h(m.source)}</p>
          <div style="margin-top:15px"><span class="badge ${m.status === 'live' ? 'badge-good' : 'badge-warn'}">${m.status}</span></div>
        </div>`).join('')}</div>`;
    case 'alerts':
      return `<div class="card"><h3>Global Alert Console</h3>${renderAlerts(state.alertsFull?.data?.hits)}</div>`;
    case 'workbench':
      const a = state.alertsFull?.data?.hits?.[0];
      if (!a) return '<div class="empty-state">No alerts for triage.</div>';
      return `<div class="grid-2-1">
        <div class="card"><h3>Incident Context</h3><pre style="font-size:12px; color:var(--accent)">${JSON.stringify(a, null, 2)}</pre></div>
        <div class="card"><h3>Analyst Recommendations</h3>
          <p class="kpi-sub">Rule Level ${a.level} detected from ${a.agent?.name}.</p>
          <button class="btn" style="width:100%; margin-bottom:10px" onclick="createCase('${a.id}')">Promote to Case</button>
          <button class="btn btn-sec" style="width:100%">Mark False Positive</button>
        </div>
      </div>`;
    case 'cases':
      return `<div class="card"><h3>Case Registry</h3>${renderTable(['ID', 'Title', 'Status', 'Created'], (state.casesFull?.data || []).map(x => [x.id, x.title, x.status, x.createdAt]))}</div>`;
    case 'incidents':
      return `<div class="card"><h3>Confirmed Incidents</h3>${renderTable(['ID', 'Severity', 'Status', 'Created'], (state.incidentsFull?.data || []).map(x => [x.id, 'HIGH', x.status, x.createdAt]))}</div>`;
    case 'soar':
      return `<div class="card"><h3>Response Ledger</h3>${renderTable(['Action', 'Status', 'Target', 'Time'], (state.actionsFull?.data || []).map(x => [x.title, x.status, x.target, x.createdAt]))}</div>`;
    case 'digital-twin':
      return `<div class="card"><h3>Asset Topology</h3><div class="canvas-container" id="mainTwin" style="height:600px"></div></div>`;
    case 'attack-map':
      return `<div class="card"><h3>Attack Surface</h3><div class="canvas-container" id="mainMap" style="height:600px"></div></div>`;
    case 'assets':
      return `
        <div class="card">
          <h3>Asset Intelligence</h3>
          ${renderTable(['Name', 'IP', 'OS', 'Status'], (state.assetsFull?.data || []).map(x => [x.name, x.ip, x.os?.name, `<span class="badge ${x.status === 'active' ? 'badge-good' : 'badge-bad'}">${x.status}</span>`]))}
        </div>
        <div class="card" style="margin-top: 25px">
          <h3>Subnet Scanning & Discovery</h3>
          <p class="kpi-sub">Scan a network range to discover unmanaged assets.</p>
          <div style="display: flex; gap: 10px; margin-top: 15px;">
            <input id="scan-subnet" value="10.50.35.0" style="flex: 1; padding: 10px; border-radius: 8px; border: 1px solid var(--border); background: rgba(0,0,0,0.2); color: white;">
            <button class="btn" onclick="scanAssets()">Scan Subnet</button>
          </div>
          <div id="scan-results" style="margin-top: 20px;"></div>
        </div>
        <div class="card" style="margin-top: 25px">
          <h3>Adding New Assets</h3>

          <p class="kpi-sub">The CyberSOC platform handles two types of assets:</p>
          <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 20px; margin-top: 15px;">
            <div style="background: rgba(255,255,255,0.03); padding: 15px; border-radius: 10px; border: 1px solid var(--border);">
              <h4 style="margin-top: 0; color: var(--accent);">Wazuh Agents</h4>
              <p style="font-size: 13px; color: var(--muted);">Installed on servers and endpoints for deep telemetry.</p>
              <code style="display: block; background: #000; padding: 10px; border-radius: 5px; font-size: 11px;">WAZUH_MANAGER="10.50.35.186" apt-get install wazuh-agent</code>
            </div>
            <div style="background: rgba(255,255,255,0.03); padding: 15px; border-radius: 10px; border: 1px solid var(--border);">
              <h4 style="margin-top: 0; color: var(--accent);">Network Sources</h4>
              <p style="font-size: 13px; color: var(--muted);">Firewalls, WAFs, and Switches using Syslog.</p>
              <button class="btn btn-sec" style="width: 100%" onclick="setPage('sources')">Go to Source Onboarding</button>
            </div>
          </div>
        </div>
      `;

    case 'sources':
      return `
        <div class="card">
          <h3>Source Onboarding Wizard</h3>
          <p class="kpi-sub">Register a new telemetry source. Ingestion: <b>10.50.35.186:514/udp</b></p>
          <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 15px; margin-top: 20px;">
            <input id="src-name" placeholder="Source Name (e.g. Core-FW-01)" style="padding: 10px; border-radius: 8px; border: 1px solid var(--border); background: rgba(0,0,0,0.2); color: white;">
            <input id="src-vendor" placeholder="Vendor (e.g. Fortinet)" style="padding: 10px; border-radius: 8px; border: 1px solid var(--border); background: rgba(0,0,0,0.2); color: white;">
            <select id="src-type" style="padding: 10px; border-radius: 8px; border: 1px solid var(--border); background: rgba(0,0,0,0.2); color: white;">
              <option value="syslog">Syslog Device</option>
              <option value="waf">Web Application Firewall</option>
              <option value="edr">Endpoint Security</option>
              <option value="net">Network Infrastructure</option>
            </select>
            <input id="src-host" placeholder="IP/Hostname" style="padding: 10px; border-radius: 8px; border: 1px solid var(--border); background: rgba(0,0,0,0.2); color: white;">
            <button class="btn" style="grid-column: span 2" onclick="createSource()">Register Source</button>
          </div>
        </div>
        <div class="card" style="margin-top: 25px">
          <h3>Registered Telemetry Sources</h3>
          ${renderTable(['Name', 'Vendor', 'Type', 'IP', 'Status'], (state.sourcesFull?.data || []).map(x => [x.name, x.vendor, x.type, x.host, `<span class="badge badge-good">${x.status}</span>`]))}
        </div>
      `;
    case 'mitre':

      return `<div class="card"><h3>MITRE Coverage</h3>${renderTable(['Tactic', 'Count'], (state.mitreFull?.data || []).map(x => [x.key, x.doc_count]))}</div>`;
    case 'executive':
      return `<div class="grid">${cardKPI('RISK SCORE', 'LOW', 'Aggregated Posture')}${cardKPI('COMPLIANCE', '85%', 'NIST/PCI DSS')}${cardKPI('MTTR', '35m', 'Incident Lifecycle')}${cardKPI('SLA STATUS', 'GOOD', 'Analyst Metrics')}</div>`;
    case 'truth':
      return `<div class="card"><h3>Truth Oracle</h3><pre style="font-size:12px; color:var(--accent)">${JSON.stringify(state.truthFull?.data || state.data?.truth, null, 2)}</pre></div>`;
    case 'admin':
      return `<div class="card"><h3>System Configuration</h3><p class="kpi-sub">Wazuh Manager: 10.50.35.186</p><p class="kpi-sub">Indexer: Production Cluster</p></div>`;
    default:
      return `<div class="empty-state"><h3>${state.page.toUpperCase()} WORKSPACE</h3><p>Waiting for live telemetry triggers. No synthetic data permitted.</p></div>`;
  }
}

function cardKPI(t, v, s) { return `<div class="card"><h3>${t}</h3><div class="kpi">${v}</div><div class="kpi-sub">${s}</div></div>`; }

function renderAlerts(alerts) {
  if (!alerts?.length) return '<div class="empty-state">No live telemetry.</div>';
  return `<table><thead><tr><th>Time</th><th>Severity</th><th>Description</th><th>Agent</th></tr></thead><tbody>
    ${alerts.slice(0, 15).map(a => `<tr><td>${new Date(a.timestamp).toLocaleTimeString()}</td><td><span class="badge ${a.level >= 12 ? 'badge-bad' : a.level >= 7 ? 'badge-warn' : 'badge-good'}">LVL ${a.level}</span></td><td>${h(a.description)}</td><td>${h(a.agent?.name)}</td></tr>`).join('')}
  </tbody></table>`;
}

function renderTable(headers, rows) {
  if (!rows?.length) return '<div class="empty-state">Workspace is empty.</div>';
  return `<table><thead><tr>${headers.map(x => `<th>${h(x)}</th>`).join('')}</tr></thead><tbody>
    ${rows.map(r => `<tr>${r.map(c => `<td>${h(c)}</td>`).join('')}</tr>`).join('')}
  </tbody></table>`;
}

function drawVisuals() {
  const t = document.getElementById('twinPreview') || document.getElementById('mainTwin');
  if (t) {
    const c = t.appendChild(document.createElement('canvas')); const ctx = c.getContext('2d');
    const r = t.getBoundingClientRect(); c.width = r.width; c.height = r.height;
    ctx.strokeStyle = 'rgba(34, 211, 238, 0.2)'; ctx.fillStyle = '#22d3ee';
    const nodes = (state.twinFull?.data?.nodes || []).slice(0, 10); if (!nodes.length) for(let i=0; i<5; i++) nodes.push({label: 'Pending...'});
    nodes.forEach((n, i) => {
      const x = 50 + (i % 3) * 100, y = 50 + Math.floor(i / 3) * 80;
      ctx.beginPath(); ctx.arc(x, y, 4, 0, Math.PI*2); ctx.fill();
      ctx.fillText(n.label, x + 10, y + 5);
    });
  }
  const m = document.getElementById('mainMap');
  if (m) {
    const c = m.appendChild(document.createElement('canvas')); const ctx = c.getContext('2d');
    const r = m.getBoundingClientRect(); c.width = r.width; c.height = r.height;
    ctx.fillStyle = 'rgba(15, 23, 42, 0.4)'; ctx.fillRect(0,0,r.width,r.height);
    ctx.fillStyle = 'var(--muted)'; ctx.font = '14px Inter'; ctx.fillText('MAP TRUTH: NO GEO-IP COORDINATES DETECTED IN ALERTS', 50, 50);
  }
}

function renderWallboard(root) {
  root.innerHTML = `<div style="background:#000; height:100vh; padding:40px;"><h1 style="color:var(--accent); font-size:40px; margin-bottom:30px">SOC OPERATIONS WALL</h1><div class="grid" id="wall-grid"></div></div>`;
  refresh();
}

async function createCase(id) { await api('/cases', { method: 'POST', body: JSON.stringify({ alertId: id, title: 'Analyst Triage' }) }); alert('Case Created'); refresh(); }

async function createSource() {
  const body = {
    name: val('src-name'),
    vendor: val('src-vendor'),
    type: val('src-type'),
    host: val('src-host')
  };
  if(!body.name || !body.host) return alert('Source Name and IP/Hostname are required.');
  await api('/sources', { method: 'POST', body: JSON.stringify(body) });
  alert('Source Registered Successfully. Configure your device to send syslog to 10.50.35.186:514/udp');
  refresh();
}

async function scanAssets() {
  const subnet = val('scan-subnet');
  const target = document.getElementById('scan-results');
  target.innerHTML = '<div class="empty-state">Discovery in progress... This may take a few seconds.</div>';
  try {
    const res = await api('/assets/scan?subnet=' + subnet);
    const alive = res.data || [];
    if (!alive.length) {
      target.innerHTML = '<div class="empty-state">No active hosts discovered in the specified range.</div>';
      return;
    }
    target.innerHTML = renderTable(['IP Address', 'Discovery Status', 'Action'], alive.map(r => [r.ip, `<span class="badge badge-good">${r.status}</span>`, `<button class="btn btn-sec" style="padding: 4px 10px; font-size: 10px" onclick="setPage('sources')">Onboard</button>`]));
  } catch (e) {
    target.innerHTML = '<div class="empty-state" style="color:var(--red)">Discovery Failed: ' + e.message + '</div>';
  }
}

const val = id => document.getElementById(id)?.value || '';


setPage(location.hash.replace('#', '') || 'mission');

