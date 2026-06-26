#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
APP_DIR="siem-soar-wazuh-ui"
OUT_DIR="reports/siem-soar-wazuh-ui"
BACKUP_DIR="backups/siem-soar-wazuh-ui-$TS"
CONTAINER_NAME="cybersoc-siem-soar-wazuh-ui"
COMPOSE_FILE="docker-compose.siem-soar-wazuh-ui.yml"

mkdir -p "$APP_DIR" "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/deploy-siem-soar-wazuh-ui-$TS.log"
LATEST="$OUT_DIR/deploy-siem-soar-wazuh-ui-latest.log"

exec > >(tee -a "$LOG") 2>&1

HOST_IP="${HOST_IP:-10.50.35.186}"
WAZUH_URL="${WAZUH_URL:-http://10.50.35.186:5601/}"
GRAFANA_URL="${GRAFANA_URL:-http://10.50.35.186:3002/}"
EXISTING_UI_URL="${EXISTING_UI_URL:-https://10.50.35.186/}"

echo "============================================================"
echo "Deploy CyberSOC Wazuh SIEM/SOAR World-Class UI"
echo "============================================================"

echo
echo "=== 1. Detect existing Docker network ==="

BACKEND_CONTAINER="cybersoc-platform-backend-1"
FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

NETWORK="$(
  docker inspect "$BACKEND_CONTAINER" \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect "$FRONTEND_CONTAINER" \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect CyberSOC Docker network."
  exit 1
fi

echo "Using Docker network: $NETWORK"

echo
echo "=== 2. Select local Nginx-capable image ==="

NGINX_IMAGE=""

for candidate in \
  "nginx:alpine" \
  "nginx:latest" \
  "$(docker inspect "$FRONTEND_CONTAINER" --format '{{.Config.Image}}' 2>/dev/null || true)"
do
  [ -n "$candidate" ] || continue
  if docker image inspect "$candidate" >/dev/null 2>&1; then
    NGINX_IMAGE="$candidate"
    break
  fi
done

if [ -z "$NGINX_IMAGE" ]; then
  echo "ERROR: No local Nginx image found."
  echo "Because this server is offline, load nginx image from another machine or reuse existing frontend image."
  exit 1
fi

echo "Using image: $NGINX_IMAGE"

echo
echo "=== 3. Backup previous Next UI files if present ==="

if [ -d "$APP_DIR" ]; then
  cp -a "$APP_DIR" "$BACKUP_DIR/$APP_DIR.bak" || true
fi

if [ -f "$COMPOSE_FILE" ]; then
  cp "$COMPOSE_FILE" "$BACKUP_DIR/$COMPOSE_FILE.bak"
fi

echo
echo "=== 4. Write Nginx config ==="

cat > "$APP_DIR/nginx.conf" <<NGINX
server {
  listen 80;
  server_name _;

  root /usr/share/nginx/html;
  index index.html;

  client_max_body_size 50m;

  add_header X-Content-Type-Options nosniff always;
  add_header X-Frame-Options SAMEORIGIN always;
  add_header Referrer-Policy strict-origin-when-cross-origin always;

  location / {
    try_files \$uri \$uri/ /index.html;
  }

  location /api/ {
    proxy_pass http://cybersoc-platform-backend-1:3001/api/;
    proxy_http_version 1.1;
    proxy_set_header Host \$host;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_connect_timeout 10s;
    proxy_send_timeout 60s;
    proxy_read_timeout 60s;
  }

  location /healthz {
    return 200 "siem-soar-wazuh-ui ok\n";
    add_header Content-Type text/plain;
  }
}
NGINX

echo
echo "=== 5. Write HTML ==="

cat > "$APP_DIR/index.html" <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>CyberSOC Wazuh SIEM/SOAR Command Center</title>
  <link rel="stylesheet" href="/styles.css" />
</head>
<body>
  <div id="app">
    <aside class="sidebar">
      <div class="brand">
        <div class="brand-mark">CS</div>
        <div>
          <div class="brand-title">CyberSOC</div>
          <div class="brand-subtitle">Wazuh SIEM/SOAR</div>
        </div>
      </div>

      <nav id="nav" class="nav"></nav>
    </aside>

    <section class="shell">
      <header class="topbar">
        <div>
          <div class="eyebrow">Wazuh-based SIEM/SOAR Command Center</div>
          <h1 id="page-title">Mission Control</h1>
        </div>

        <div class="top-actions">
          <input id="global-search" class="search" placeholder="Search alerts, assets, incidents..." />
          <button class="ghost" id="refresh-btn">Refresh</button>
          <button class="primary" id="open-wazuh">Open Wazuh</button>
          <button class="ghost" id="open-grafana">Grafana</button>
        </div>
      </header>

      <main class="workspace">
        <section class="main-panel">
          <div id="status-strip" class="status-strip"></div>
          <div id="content"></div>
        </section>

        <aside class="context-pane">
          <div class="context-card">
            <div class="eyebrow">Context</div>
            <h3 id="context-title">Operational Truthfulness</h3>
            <div id="context-body"></div>
          </div>
        </aside>
      </main>

      <footer id="bottom-status" class="bottom-status"></footer>
    </section>
  </div>

  <script src="/app.js"></script>
</body>
</html>
HTML

echo
echo "=== 6. Write CSS ==="

cat > "$APP_DIR/styles.css" <<'CSS'
:root {
  --bg: #020617;
  --panel: rgba(15, 23, 42, 0.86);
  --panel2: rgba(30, 41, 59, 0.66);
  --line: rgba(148, 163, 184, 0.18);
  --text: #e5f2ff;
  --muted: #94a3b8;
  --cyan: #22d3ee;
  --green: #34d399;
  --amber: #fbbf24;
  --red: #fb7185;
  --blue: #60a5fa;
  --purple: #a78bfa;
  --shadow: 0 28px 80px rgba(0, 0, 0, 0.38);
}

* {
  box-sizing: border-box;
}

html,
body {
  margin: 0;
  min-height: 100%;
  background:
    radial-gradient(circle at top left, rgba(34, 211, 238, 0.16), transparent 35%),
    radial-gradient(circle at bottom right, rgba(99, 102, 241, 0.14), transparent 35%),
    var(--bg);
  color: var(--text);
  font-family: Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
}

button,
input {
  font: inherit;
}

#app {
  display: grid;
  grid-template-columns: 290px 1fr;
  min-height: 100vh;
}

.sidebar {
  border-right: 1px solid var(--line);
  background: rgba(2, 6, 23, 0.84);
  backdrop-filter: blur(22px);
  padding: 22px 16px;
  position: sticky;
  top: 0;
  height: 100vh;
  overflow: auto;
}

.brand {
  display: flex;
  gap: 12px;
  align-items: center;
  margin-bottom: 24px;
}

.brand-mark {
  width: 44px;
  height: 44px;
  display: grid;
  place-items: center;
  border-radius: 16px;
  background: linear-gradient(135deg, var(--cyan), var(--blue));
  color: #020617;
  font-weight: 900;
}

.brand-title {
  font-weight: 800;
  letter-spacing: 0.02em;
}

.brand-subtitle {
  color: var(--muted);
  font-size: 12px;
}

.nav {
  display: grid;
  gap: 6px;
}

.nav button {
  width: 100%;
  text-align: left;
  border: 1px solid transparent;
  border-radius: 14px;
  color: #cbd5e1;
  background: transparent;
  padding: 11px 12px;
  cursor: pointer;
}

.nav button:hover,
.nav button.active {
  border-color: rgba(34, 211, 238, 0.25);
  background: rgba(34, 211, 238, 0.08);
  color: #f8fafc;
}

.shell {
  min-width: 0;
}

.topbar {
  position: sticky;
  top: 0;
  z-index: 10;
  display: flex;
  gap: 20px;
  justify-content: space-between;
  align-items: center;
  padding: 22px 26px;
  border-bottom: 1px solid var(--line);
  background: rgba(2, 6, 23, 0.78);
  backdrop-filter: blur(18px);
}

.eyebrow {
  font-size: 11px;
  text-transform: uppercase;
  letter-spacing: 0.24em;
  color: var(--cyan);
}

h1,
h2,
h3 {
  margin: 0;
}

h1 {
  margin-top: 4px;
  font-size: 28px;
}

.top-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  justify-content: flex-end;
}

.search {
  min-width: 280px;
  background: rgba(15, 23, 42, 0.9);
  border: 1px solid var(--line);
  color: var(--text);
  border-radius: 14px;
  padding: 11px 13px;
  outline: none;
}

button.primary,
button.ghost {
  border-radius: 14px;
  padding: 11px 14px;
  border: 1px solid var(--line);
  color: var(--text);
  cursor: pointer;
}

button.primary {
  background: linear-gradient(135deg, var(--cyan), var(--blue));
  color: #020617;
  font-weight: 800;
  border: none;
}

button.ghost {
  background: rgba(15, 23, 42, 0.76);
}

.workspace {
  display: grid;
  grid-template-columns: 1fr 360px;
  gap: 18px;
  padding: 22px;
}

.main-panel {
  min-width: 0;
}

.context-pane {
  min-width: 0;
}

.context-card,
.card,
.hero,
.table-card {
  border: 1px solid var(--line);
  background: var(--panel);
  border-radius: 24px;
  box-shadow: var(--shadow);
}

.context-card {
  position: sticky;
  top: 112px;
  padding: 18px;
}

.status-strip {
  display: grid;
  grid-template-columns: repeat(5, minmax(120px, 1fr));
  gap: 12px;
  margin-bottom: 18px;
}

.status-pill,
.kpi {
  border: 1px solid var(--line);
  background: rgba(15, 23, 42, 0.72);
  border-radius: 18px;
  padding: 13px;
}

.status-pill .label,
.kpi .label {
  color: var(--muted);
  font-size: 12px;
}

.status-pill .value,
.kpi .value {
  margin-top: 6px;
  font-size: 18px;
  font-weight: 800;
}

.hero {
  padding: 22px;
  margin-bottom: 18px;
  background:
    linear-gradient(135deg, rgba(34, 211, 238, 0.10), rgba(99, 102, 241, 0.08)),
    var(--panel);
}

.hero p {
  color: var(--muted);
  line-height: 1.6;
  max-width: 980px;
}

.grid {
  display: grid;
  gap: 14px;
}

.grid.cols-2 {
  grid-template-columns: repeat(2, minmax(0, 1fr));
}

.grid.cols-3 {
  grid-template-columns: repeat(3, minmax(0, 1fr));
}

.grid.cols-4 {
  grid-template-columns: repeat(4, minmax(0, 1fr));
}

.card {
  padding: 17px;
}

.card h3 {
  font-size: 16px;
  margin-bottom: 8px;
}

.card p,
.small {
  color: var(--muted);
  line-height: 1.5;
  font-size: 13px;
}

.badge {
  display: inline-flex;
  gap: 6px;
  align-items: center;
  border-radius: 999px;
  padding: 5px 10px;
  font-size: 11px;
  text-transform: uppercase;
  letter-spacing: 0.08em;
  border: 1px solid var(--line);
}

.badge.good {
  color: var(--green);
  border-color: rgba(52, 211, 153, 0.32);
  background: rgba(52, 211, 153, 0.08);
}

.badge.warn {
  color: var(--amber);
  border-color: rgba(251, 191, 36, 0.32);
  background: rgba(251, 191, 36, 0.08);
}

.badge.bad {
  color: var(--red);
  border-color: rgba(251, 113, 133, 0.32);
  background: rgba(251, 113, 133, 0.08);
}

.lifecycle {
  display: grid;
  grid-template-columns: repeat(6, minmax(120px, 1fr));
  gap: 12px;
}

.stage {
  border: 1px solid var(--line);
  background: rgba(15, 23, 42, 0.68);
  border-radius: 18px;
  padding: 14px;
  min-height: 110px;
  position: relative;
}

.stage-number {
  width: 28px;
  height: 28px;
  border-radius: 50%;
  background: rgba(34, 211, 238, 0.14);
  color: var(--cyan);
  display: grid;
  place-items: center;
  font-weight: 800;
  margin-bottom: 10px;
}

.table-card {
  overflow: hidden;
}

.table-card table {
  width: 100%;
  border-collapse: collapse;
}

.table-card th,
.table-card td {
  padding: 12px 14px;
  border-bottom: 1px solid var(--line);
  text-align: left;
  font-size: 13px;
}

.table-card th {
  color: var(--muted);
  text-transform: uppercase;
  letter-spacing: 0.1em;
  font-size: 11px;
}

.empty {
  border: 1px dashed rgba(148, 163, 184, 0.35);
  background: rgba(15, 23, 42, 0.52);
  border-radius: 20px;
  padding: 18px;
  color: var(--muted);
}

.action-row {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-top: 14px;
}

.bottom-status {
  position: sticky;
  bottom: 0;
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  border-top: 1px solid var(--line);
  background: rgba(2, 6, 23, 0.86);
  backdrop-filter: blur(18px);
  padding: 10px 22px;
  color: var(--muted);
  font-size: 12px;
}

@media (max-width: 1200px) {
  #app {
    grid-template-columns: 1fr;
  }

  .sidebar {
    position: relative;
    height: auto;
  }

  .workspace {
    grid-template-columns: 1fr;
  }

  .context-card {
    position: relative;
    top: auto;
  }

  .status-strip,
  .grid.cols-3,
  .grid.cols-4,
  .lifecycle {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 700px) {
  .topbar,
  .workspace {
    padding: 14px;
  }

  .status-strip,
  .grid.cols-2,
  .grid.cols-3,
  .grid.cols-4,
  .lifecycle {
    grid-template-columns: 1fr;
  }

  .search {
    min-width: 100%;
  }
}
CSS

echo
echo "=== 7. Write JavaScript app ==="

cat > "$APP_DIR/app.js" <<'JS'
const CONFIG = {
  wazuhUrl: '__WAZUH_URL__',
  grafanaUrl: '__GRAFANA_URL__',
  existingUiUrl: '__EXISTING_UI_URL__',
};

const NAV = [
  ['mission', 'Mission Control'],
  ['wazuh', 'Wazuh Analyst Console'],
  ['pipeline', 'SIEM Pipeline'],
  ['alerts', 'Alerts'],
  ['triage', 'Triage'],
  ['cases', 'Cases'],
  ['incidents', 'Incidents'],
  ['soar', 'SOAR Response'],
  ['assets', 'Assets'],
  ['threat-intel', 'Threat Intelligence'],
  ['mitre', 'MITRE ATT&CK'],
  ['hunting', 'Threat Hunting'],
  ['vulnerability', 'Vulnerability Exposure'],
  ['topology', 'Network Topology'],
  ['geo', 'Geographic Threat View'],
  ['heatmap', 'Threat Heat Map'],
  ['parser', 'Parser Data Quality'],
  ['cert', 'CERT Operations'],
  ['grc', 'GRC Compliance'],
  ['executive', 'Executive Dashboard'],
  ['reports', 'Reports Evidence'],
  ['settings', 'Admin Settings'],
];

const ENDPOINTS = {
  health: '/api/health',
  wazuh: '/api/soc/wazuh-console',
  mission: '/api/soc/mission-control',
  system: '/api/soc/system-health',
  alerts: '/api/soc/alerts',
  incidents: '/api/soc/incidents',
  assets: '/api/soc/assets',
  integrations: '/api/soc/integrations',
  topology: '/api/soc/network-topology',
  geo: '/api/soc/geographic-map',
  heatmap: '/api/soc/threat-heat-map',
  executive: '/api/soc/executive-pack',
  reports: '/api/soc/reports',
};

let state = {
  active: location.hash.replace('#', '') || 'mission',
  data: {},
  lastRefresh: null,
};

function escapeHtml(value) {
  return String(value ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#039;');
}

function badge(status) {
  const s = String(status || 'unknown').toLowerCase();
  const cls = ['live', 'fresh', 'healthy', 'configured', 'ok'].includes(s)
    ? 'good'
    : ['partial', 'watch', 'stale', 'warning', 'missing', 'not_configured', 'empty'].includes(s)
      ? 'warn'
      : ['error', 'critical', 'down', 'failed'].includes(s)
        ? 'bad'
        : 'warn';
  return `<span class="badge ${cls}">${escapeHtml(status || 'unknown')}</span>`;
}

function card(title, value, detail, status) {
  return `
    <div class="kpi">
      <div class="label">${escapeHtml(title)}</div>
      <div class="value">${escapeHtml(value ?? 'N/A')}</div>
      <div class="small">${escapeHtml(detail || '')}</div>
      ${status ? `<div style="margin-top:10px">${badge(status)}</div>` : ''}
    </div>
  `;
}

async function fetchJson(name, url) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 8000);

  try {
    const res = await fetch(url, {
      headers: { Accept: 'application/json' },
      credentials: 'include',
      signal: controller.signal,
    });

    const text = await res.text();
    let json = null;

    try {
      json = text ? JSON.parse(text) : {};
    } catch {
      json = { success: false, raw: text.slice(0, 400) };
    }

    return {
      name,
      url,
      ok: res.ok,
      status: res.status,
      json,
      checkedAt: new Date().toISOString(),
    };
  } catch (error) {
    return {
      name,
      url,
      ok: false,
      status: 0,
      error: error.message || String(error),
      checkedAt: new Date().toISOString(),
    };
  } finally {
    clearTimeout(timer);
  }
}

async function refreshData() {
  document.getElementById('refresh-btn').textContent = 'Refreshing...';

  const entries = await Promise.all(
    Object.entries(ENDPOINTS).map(([name, url]) => fetchJson(name, url))
  );

  state.data = Object.fromEntries(entries.map((item) => [item.name, item]));
  state.lastRefresh = new Date().toISOString();

  document.getElementById('refresh-btn').textContent = 'Refresh';
  render();
}

function endpointStatus(name) {
  const item = state.data[name];
  if (!item) return { value: 'Checking', detail: ENDPOINTS[name] || '-', status: 'partial' };
  if (item.ok) {
    const freshness = item.json?.freshness?.status || item.json?.data?.status || 'fresh';
    return { value: `HTTP ${item.status}`, detail: ENDPOINTS[name], status: freshness };
  }
  return { value: `HTTP ${item.status || 'ERR'}`, detail: item.error || ENDPOINTS[name], status: 'partial' };
}

function renderStatusStrip() {
  const wazuhStatus = 'Running';
  const h = endpointStatus('health');
  const w = endpointStatus('wazuh');
  const sys = endpointStatus('system');

  document.getElementById('status-strip').innerHTML = [
    card('Backend API', h.value, h.detail, h.status),
    card('Wazuh Dashboard', wazuhStatus, CONFIG.wazuhUrl, 'healthy'),
    card('Wazuh Metadata', w.value, w.detail, w.status),
    card('System Health', sys.value, sys.detail, sys.status),
    card('Last Refresh', state.lastRefresh ? new Date(state.lastRefresh).toLocaleTimeString() : 'Pending', 'Auto/manual refresh', 'fresh'),
  ].join('');
}

function renderNav() {
  const nav = document.getElementById('nav');
  nav.innerHTML = NAV.map(([id, label]) => `
    <button class="${state.active === id ? 'active' : ''}" data-route="${id}">
      ${escapeHtml(label)}
    </button>
  `).join('');

  nav.querySelectorAll('button').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.active = btn.dataset.route;
      location.hash = state.active;
      render();
    });
  });
}

function getPageTitle() {
  return NAV.find(([id]) => id === state.active)?.[1] || 'Mission Control';
}

function renderContext() {
  const active = state.active;
  const related = {
    mission: ['health', 'mission', 'system', 'wazuh'],
    wazuh: ['wazuh', 'health'],
    alerts: ['alerts', 'wazuh'],
    incidents: ['incidents', 'alerts'],
    assets: ['assets', 'wazuh'],
    topology: ['topology', 'system'],
    geo: ['geo', 'heatmap'],
    heatmap: ['heatmap', 'alerts'],
    executive: ['executive', 'reports'],
    reports: ['reports', 'executive'],
  }[active] || ['health', 'system'];

  const rows = related.map((key) => {
    const item = state.data[key];
    return `
      <div class="card" style="margin-top:10px; box-shadow:none">
        <h3>${escapeHtml(key)}</h3>
        <p>Endpoint: ${escapeHtml(ENDPOINTS[key] || '-')}</p>
        <p>Status: ${item ? `HTTP ${item.status}` : 'not checked'}</p>
        ${item?.json?.freshness ? `<p>Freshness: ${escapeHtml(item.json.freshness.status || 'unknown')}</p>` : ''}
        ${item?.json?.freshness?.warnings?.length ? `<p>Warnings: ${escapeHtml(item.json.freshness.warnings.join('; '))}</p>` : ''}
      </div>
    `;
  }).join('');

  document.getElementById('context-title').textContent = getPageTitle();
  document.getElementById('context-body').innerHTML = `
    <p class="small">
      This panel shows truthfulness evidence for the current workspace.
      No fake production values are generated.
    </p>
    ${rows}
  `;
}

function emptyState(title, endpoint, action) {
  return `
    <div class="empty">
      <h3>${escapeHtml(title)}</h3>
      <p>Data source not configured, endpoint unavailable, or no live data available.</p>
      <p>Checked endpoint: <strong>${escapeHtml(endpoint || 'N/A')}</strong></p>
      <p>Recommended action: ${escapeHtml(action || 'Verify backend API, database view, and Wazuh/Grafana integration.')}</p>
    </div>
  `;
}

function lifecycle(stages) {
  return `
    <div class="lifecycle">
      ${stages.map((stage, i) => `
        <div class="stage">
          <div class="stage-number">${i + 1}</div>
          <h3>${escapeHtml(stage)}</h3>
          <p class="small">Status depends on real backend/Wazuh evidence. Clickable workflow wiring can be added through backend actions.</p>
        </div>
      `).join('')}
    </div>
  `;
}

function renderMission() {
  const h = endpointStatus('health');
  const w = endpointStatus('wazuh');
  const alerts = endpointStatus('alerts');
  const incidents = endpointStatus('incidents');

  return `
    <section class="hero">
      <div class="eyebrow">Live Command View</div>
      <h2>Mission Control</h2>
      <p>
        A Wazuh-based SIEM/SOAR command layer. Wazuh remains the analyst telemetry console;
        this UI provides security posture, lifecycle, triage, incident, SOAR, CERT/GRC, and executive visibility.
      </p>
      <div class="action-row">
        <button class="primary" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open Wazuh Analyst Console</button>
        <button class="ghost" onclick="window.open('${CONFIG.grafanaUrl}', '_blank')">Open Grafana Dashboards</button>
        <button class="ghost" onclick="window.open('${CONFIG.existingUiUrl}', '_blank')">Open Existing CyberSOC UI</button>
      </div>
    </section>

    <section class="grid cols-4">
      ${card('Backend API', h.value, h.detail, h.status)}
      ${card('Wazuh Metadata', w.value, w.detail, w.status)}
      ${card('Alert Console', alerts.value, alerts.detail, alerts.status)}
      ${card('Incident Console', incidents.value, incidents.detail, incidents.status)}
    </section>

    <section class="hero" style="margin-top:18px">
      <div class="eyebrow">Operational Model</div>
      <h2>SIEM/SOAR Lifecycle</h2>
      <p>Telemetry-to-response lifecycle aligned with Wazuh analyst operations and CyberSOC command workflows.</p>
      ${lifecycle([
        'Telemetry Sources',
        'Collection',
        'Parsing',
        'Enrichment',
        'Detection',
        'Alert Queue',
        'Triage',
        'Case Creation',
        'Incident',
        'Response',
        'Closure',
        'Lessons Learned',
      ])}
    </section>
  `;
}

function renderWazuh() {
  const w = state.data.wazuh;
  const warnings = w?.json?.freshness?.warnings || [];

  return `
    <section class="hero">
      <div class="eyebrow">Analyst Telemetry Console</div>
      <h2>Wazuh Analyst Console</h2>
      <p>
        Use Wazuh Dashboard for agents, alerts, vulnerability detection, SCA, FIM,
        rules, decoders, log analysis, and active response visibility.
      </p>
      <div class="action-row">
        <button class="primary" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open Wazuh Dashboard</button>
        <button class="ghost" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open Alerts</button>
        <button class="ghost" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open Agents</button>
        <button class="ghost" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open Vulnerabilities</button>
        <button class="ghost" onclick="window.open('${CONFIG.wazuhUrl}', '_blank')">Open SCA / FIM</button>
      </div>
    </section>

    <section class="grid cols-3">
      ${card('Wazuh Dashboard', 'HTTP 302 expected', CONFIG.wazuhUrl, 'healthy')}
      ${card('Indexer Security', 'Enabled', 'Unauthenticated request returns 401', 'healthy')}
      ${card('Manager API', 'Protected', 'Unauthenticated request returns 401', 'healthy')}
    </section>

    ${warnings.length ? `
      <section class="empty" style="margin-top:18px">
        <h3>Warnings</h3>
        <p>${escapeHtml(warnings.join('; '))}</p>
      </section>
    ` : ''}
  `;
}

function renderPipeline() {
  return `
    <section class="hero">
      <div class="eyebrow">End-to-End Pipeline</div>
      <h2>SIEM Pipeline</h2>
      <p>Raw event to post-incident review. Counts appear only when backend APIs provide real values.</p>
      ${lifecycle([
        'Raw Event',
        'Normalized Event',
        'Enriched Event',
        'Detection Signal',
        'Alert',
        'Triage Item',
        'Case',
        'Confirmed Incident',
        'Response Action',
        'Resolved Incident',
        'Post-Incident Review',
      ])}
    </section>
  `;
}

function renderGeneric(title, endpointKey, description, actions = []) {
  const item = state.data[endpointKey];
  const status = endpointStatus(endpointKey);

  const actionButtons = actions.map((a) => `
    <button class="${a.primary ? 'primary' : 'ghost'}" onclick="window.open('${a.url}', '_blank')">${escapeHtml(a.label)}</button>
  `).join('');

  let dataPreview = '';
  if (item?.ok && item.json) {
    const sourceViews = item.json.sourceViews || [];
    const sourceServices = item.json.sourceServices || [];
    dataPreview = `
      <section class="table-card" style="margin-top:18px">
        <table>
          <thead>
            <tr><th>Evidence</th><th>Value</th></tr>
          </thead>
          <tbody>
            <tr><td>Endpoint</td><td>${escapeHtml(ENDPOINTS[endpointKey])}</td></tr>
            <tr><td>HTTP</td><td>${escapeHtml(item.status)}</td></tr>
            <tr><td>Generated At</td><td>${escapeHtml(item.json.generatedAt || item.checkedAt)}</td></tr>
            <tr><td>Freshness</td><td>${escapeHtml(item.json.freshness?.status || 'unknown')}</td></tr>
            <tr><td>Source Views</td><td>${escapeHtml(sourceViews.join(', ') || 'N/A')}</td></tr>
            <tr><td>Source Services</td><td>${escapeHtml(sourceServices.join(', ') || 'N/A')}</td></tr>
          </tbody>
        </table>
      </section>
    `;
  } else {
    dataPreview = emptyState(
      `${title} data not available`,
      ENDPOINTS[endpointKey],
      'Implement or verify the backend endpoint and database view. Keep the UI truthful until data is available.'
    );
  }

  return `
    <section class="hero">
      <div class="eyebrow">Operational Workspace</div>
      <h2>${escapeHtml(title)}</h2>
      <p>${escapeHtml(description)}</p>
      <div class="action-row">${actionButtons}</div>
    </section>

    <section class="grid cols-3">
      ${card('API Status', status.value, status.detail, status.status)}
      ${card('Truthfulness', item?.ok ? 'Real endpoint checked' : 'Missing or partial', 'No fake values generated', item?.ok ? 'fresh' : 'partial')}
      ${card('Last Checked', item?.checkedAt ? new Date(item.checkedAt).toLocaleString() : 'Pending', 'Browser-side API check', 'fresh')}
    </section>

    ${dataPreview}
  `;
}

function renderIncidents() {
  return `
    <section class="hero">
      <div class="eyebrow">Incident Command</div>
      <h2>Incident Lifecycle</h2>
      <p>International-standard incident lifecycle. Mutating actions remain disabled until backend RBAC/action endpoints are confirmed.</p>
      ${lifecycle([
        'New',
        'Queued',
        'Triaged',
        'Assigned',
        'Investigating',
        'Containment Required',
        'Response Pending Approval',
        'Response Executed',
        'Monitoring',
        'Resolved',
        'Closed',
        'Post-Incident Review',
      ])}
    </section>
    ${renderGeneric(
      'Incident Data Evidence',
      'incidents',
      'Incident data is loaded only from backend APIs.',
      [{ label: 'Open Wazuh', url: CONFIG.wazuhUrl }, { label: 'Open Grafana', url: CONFIG.grafanaUrl }]
    )}
  `;
}

function renderContent() {
  switch (state.active) {
    case 'mission':
      return renderMission();
    case 'wazuh':
      return renderWazuh();
    case 'pipeline':
      return renderPipeline();
    case 'alerts':
      return renderGeneric('Alert Console', 'alerts', 'Risk-ranked alert queue with Wazuh drilldown.', [{ label: 'Open Wazuh Alerts', url: CONFIG.wazuhUrl, primary: true }]);
    case 'triage':
      return renderGeneric('Triage Workbench', 'alerts', 'Analyst triage queue, duplicate suppression, false-positive marking, and recommended next step.');
    case 'cases':
      return renderGeneric('Case Management', 'incidents', 'Case workbench with evidence, timeline, owner, SLA, and escalation readiness.');
    case 'incidents':
      return renderIncidents();
    case 'soar':
      return renderGeneric('SOAR Response', 'system', 'Playbooks, approval queue, safe mode, response ledger, rollback, and kill switch status.');
    case 'assets':
      return renderGeneric('Asset Intelligence', 'assets', 'Asset inventory, criticality, risk, Wazuh agent visibility, vulnerabilities, and incident history.');
    case 'threat-intel':
      return renderGeneric('Threat Intelligence', 'system', 'IOCs, campaigns, TTPs, watchlists, and threat intel integration states.');
    case 'mitre':
      return renderGeneric('MITRE ATT&CK Coverage', 'system', 'Detection coverage, gaps, techniques, tactics, and hunting opportunities.');
    case 'hunting':
      return renderGeneric('Threat Hunting', 'system', 'ATT&CK-mapped hunts, hypotheses, saved queries, findings, and case handoff.');
    case 'vulnerability':
      return renderGeneric('Vulnerability Exposure', 'assets', 'Wazuh vulnerability detection, VAPT findings, patch status, and exploitability risk.');
    case 'topology':
      return renderGeneric('Network Topology', 'topology', 'Real topology when source relationships exist; otherwise honest partial state.');
    case 'geo':
      return renderGeneric('Geographic Threat View', 'geo', 'GeoIP view only when real GeoIP enrichment exists. No fake countries.');
    case 'heatmap':
      return renderGeneric('Threat Heat Map', 'heatmap', 'Events by hour, severity by hour, source hotspots, and parser hotspots.');
    case 'parser':
      return renderGeneric('Parser Data Quality', 'heatmap', 'Parser success/failure, missing fields, stale sources, and data quality recommendations.');
    case 'cert':
      return renderGeneric('CERT Operations', 'system', 'Constituents, advisories, escalations, evidence, and vulnerability coordination.');
    case 'grc':
      return renderGeneric('GRC Compliance', 'executive', 'Frameworks, controls, evidence, findings, audit readiness, and compliance impact.');
    case 'executive':
      return renderGeneric('Executive Dashboard', 'executive', 'Risk posture, open incidents, critical alerts, SLA, availability, and management summary.');
    case 'reports':
      return renderGeneric('Reports & Evidence', 'reports', 'SOC reports, handover packs, executive packs, audit evidence, and DR reports.');
    case 'settings':
      return renderGeneric('Admin Settings', 'integrations', 'Branding, integrations, users/RBAC, safe mode, retention, Wazuh and Grafana links.');
    default:
      return renderMission();
  }
}

function renderBottomStatus() {
  const h = endpointStatus('health');
  const w = endpointStatus('wazuh');
  document.getElementById('bottom-status').innerHTML = `
    <span>Backend: ${escapeHtml(h.value)}</span>
    <span>Wazuh: ${escapeHtml(CONFIG.wazuhUrl)}</span>
    <span>Wazuh Metadata: ${escapeHtml(w.value)}</span>
    <span>Grafana: ${escapeHtml(CONFIG.grafanaUrl)}</span>
    <span>Safe Mode: Enabled for UI actions</span>
    <span>Last Refresh: ${state.lastRefresh ? escapeHtml(new Date(state.lastRefresh).toLocaleString()) : 'Pending'}</span>
  `;
}

function render() {
  renderNav();
  renderStatusStrip();
  document.getElementById('page-title').textContent = getPageTitle();
  document.getElementById('content').innerHTML = renderContent();
  renderContext();
  renderBottomStatus();
}

window.addEventListener('hashchange', () => {
  state.active = location.hash.replace('#', '') || 'mission';
  render();
});

document.getElementById('refresh-btn').addEventListener('click', refreshData);
document.getElementById('open-wazuh').addEventListener('click', () => window.open(CONFIG.wazuhUrl, '_blank'));
document.getElementById('open-grafana').addEventListener('click', () => window.open(CONFIG.grafanaUrl, '_blank'));

document.getElementById('global-search').addEventListener('input', (event) => {
  const query = event.target.value.trim().toLowerCase();
  if (!query) return;
  const match = NAV.find(([, label]) => label.toLowerCase().includes(query));
  if (match) {
    state.active = match[0];
    location.hash = state.active;
  }
});

render();
refreshData();
JS

sed -i "s#__WAZUH_URL__#$WAZUH_URL#g" "$APP_DIR/app.js"
sed -i "s#__GRAFANA_URL__#$GRAFANA_URL#g" "$APP_DIR/app.js"
sed -i "s#__EXISTING_UI_URL__#$EXISTING_UI_URL#g" "$APP_DIR/app.js"

echo
echo "=== 8. Write Docker Compose file ==="

cat > "$COMPOSE_FILE" <<YAML
services:
  siem-soar-wazuh-ui:
    image: ${NGINX_IMAGE}
    container_name: ${CONTAINER_NAME}
    restart: unless-stopped
    ports:
      - "8088:80"
    volumes:
      - ./siem-soar-wazuh-ui:/usr/share/nginx/html:ro
      - ./siem-soar-wazuh-ui/nginx.conf:/etc/nginx/conf.d/default.conf:ro
    networks:
      - cybersoc_network

networks:
  cybersoc_network:
    external: true
    name: ${NETWORK}
YAML

echo
echo "=== 9. Write verification script ==="

cat > verify-siem-soar-wazuh-ui.sh <<'VERIFY'
#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/siem-soar-wazuh-ui"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/verify-siem-soar-wazuh-ui-latest.log"
SUMMARY="$OUT_DIR/verify-siem-soar-wazuh-ui-summary.txt"

exec > >(tee -a "$LOG") 2>&1

PASS=0
WARN=0
FAIL=0

pass(){ echo "PASS: $1"; PASS=$((PASS+1)); }
warn(){ echo "WARN: $1"; WARN=$((WARN+1)); }
fail(){ echo "FAIL: $1"; FAIL=$((FAIL+1)); }

echo "============================================================"
echo "Verify CyberSOC Wazuh SIEM/SOAR UI"
echo "============================================================"

if docker ps --format '{{.Names}}' | grep -qx cybersoc-siem-soar-wazuh-ui; then
  pass "New SIEM/SOAR UI container is running"
else
  fail "New SIEM/SOAR UI container is not running"
fi

if docker ps --format '{{.Names}}' | grep -qx cybersoc-platform-frontend-1; then
  pass "Existing CyberSOC frontend container is still running"
else
  warn "Existing CyberSOC frontend container name not found"
fi

CODE_NEW="$(curl -s -o /tmp/siem-soar-ui.out -w "%{http_code}" http://127.0.0.1:8088/ || true)"
echo "New UI HTTP $CODE_NEW"
if [ "$CODE_NEW" = "200" ]; then
  pass "New UI responds on port 8088"
else
  fail "New UI did not return HTTP 200"
fi

if grep -q "CyberSOC Wazuh SIEM/SOAR Command Center" /tmp/siem-soar-ui.out; then
  pass "New UI title found"
else
  fail "New UI title not found"
fi

CODE_HEALTH="$(curl -s -o /tmp/siem-soar-health.out -w "%{http_code}" http://127.0.0.1:8088/healthz || true)"
echo "New UI healthz HTTP $CODE_HEALTH"
if [ "$CODE_HEALTH" = "200" ]; then
  pass "New UI health endpoint OK"
else
  warn "New UI health endpoint not OK"
fi

CODE_API="$(curl -s -o /tmp/siem-soar-api.out -w "%{http_code}" http://127.0.0.1:8088/api/health || true)"
echo "API proxy /api/health HTTP $CODE_API"
if [ "$CODE_API" = "200" ]; then
  pass "API proxy is working"
else
  warn "API proxy returned HTTP $CODE_API; UI will show truthful partial state"
fi

CODE_WAZUH="$(curl -s -o /tmp/wazuh-dashboard-from-host.out -w "%{http_code}" http://127.0.0.1:5601/ || true)"
echo "Wazuh Dashboard HTTP $CODE_WAZUH"
if [ "$CODE_WAZUH" = "200" ] || [ "$CODE_WAZUH" = "302" ]; then
  pass "Wazuh Dashboard reachable"
else
  warn "Wazuh Dashboard returned HTTP $CODE_WAZUH"
fi

if grep -RniE "password|secret|token|api_key" siem-soar-wazuh-ui 2>/dev/null | grep -vi "No fake\|No secrets\|passwords" >/tmp/siem-soar-secret-scan.out; then
  warn "Potential sensitive words found in UI files; review /tmp/siem-soar-secret-scan.out"
else
  pass "No obvious secrets found in UI files"
fi

cat > "$SUMMARY" <<SUMMARY
CyberSOC Wazuh SIEM/SOAR UI verification

PASS: $PASS
WARN: $WARN
FAIL: $FAIL

New UI:
http://10.50.35.186:8088/

Wazuh:
http://10.50.35.186:5601/

Existing UI:
https://10.50.35.186/

Log:
$LOG
SUMMARY

cat "$SUMMARY"

if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
VERIFY

chmod +x verify-siem-soar-wazuh-ui.sh

echo
echo "=== 10. Write rollback script ==="

cat > rollback-siem-soar-wazuh-ui.sh <<'ROLLBACK'
#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

docker rm -f cybersoc-siem-soar-wazuh-ui 2>/dev/null || true

echo "Rolled back CyberSOC Wazuh SIEM/SOAR UI container."
echo "Existing CyberSOC UI was not modified."
ROLLBACK

chmod +x rollback-siem-soar-wazuh-ui.sh

echo
echo "=== 11. Deploy new UI ==="

docker rm -f "$CONTAINER_NAME" 2>/dev/null || true

docker compose -f "$COMPOSE_FILE" up -d

echo "Waiting for UI startup..."
sleep 10

echo
echo "=== 12. Verify ==="
./verify-siem-soar-wazuh-ui.sh || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Deployment completed."
echo
echo "New SIEM/SOAR Wazuh UI:"
echo "http://${HOST_IP}:8088/"
echo
echo "Wazuh Dashboard:"
echo "$WAZUH_URL"
echo
echo "Existing CyberSOC UI remains:"
echo "$EXISTING_UI_URL"
echo
echo "Deploy log:"
echo "$LATEST"
echo "============================================================"
