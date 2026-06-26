#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-live-dashboard"
BACKUP_DIR="backups/wazuh-live-dashboard-$TS"
API_DIR="wazuh-live-api"
UI_DIR="siem-soar-wazuh-ui"

mkdir -p "$OUT_DIR" "$BACKUP_DIR" "$API_DIR" "$UI_DIR"

LOG="$OUT_DIR/deploy-wazuh-live-dashboard-$TS.log"
LATEST="$OUT_DIR/deploy-wazuh-live-dashboard-latest.log"

exec > >(tee -a "$LOG") 2>&1

API_CONTAINER="cybersoc-wazuh-live-api"
UI_CONTAINER="cybersoc-siem-soar-wazuh-ui"
API_COMPOSE="docker-compose.wazuh-live-api.yml"
UI_COMPOSE="docker-compose.siem-soar-wazuh-ui.yml"

echo "============================================================"
echo "Deploy Wazuh Live Data API and wire 8088 SIEM/SOAR UI"
echo "============================================================"

echo
echo "=== 1. Detect Docker network and local Node image ==="

NETWORK="$(
  docker inspect cybersoc-platform-backend-1 \
    --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
  | head -n 1 || true
)"

if [ -z "$NETWORK" ]; then
  NETWORK="$(
    docker inspect cybersoc-wazuh-dashboard-1 \
      --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' 2>/dev/null \
    | head -n 1 || true
  )"
fi

if [ -z "$NETWORK" ]; then
  echo "ERROR: Could not detect Docker network."
  exit 1
fi

echo "Using network: $NETWORK"

NODE_IMAGE=""

for candidate in \
  "$(docker inspect cybersoc-platform-backend-1 --format '{{.Config.Image}}' 2>/dev/null || true)" \
  "node:20-alpine" \
  "node:20" \
  "node:18-alpine" \
  "node:18"
do
  [ -n "$candidate" ] || continue
  if docker image inspect "$candidate" >/dev/null 2>&1; then
    NODE_IMAGE="$candidate"
    break
  fi
done

if [ -z "$NODE_IMAGE" ]; then
  echo "ERROR: No local Node-capable Docker image found."
  echo "Because server is offline, load a node image or use existing backend image."
  exit 1
fi

echo "Using Node image: $NODE_IMAGE"

echo
echo "=== 2. Backup current files ==="

[ -f "$API_COMPOSE" ] && cp "$API_COMPOSE" "$BACKUP_DIR/$API_COMPOSE.bak"
[ -f "$UI_COMPOSE" ] && cp "$UI_COMPOSE" "$BACKUP_DIR/$UI_COMPOSE.bak"
[ -f "$UI_DIR/app.js" ] && cp "$UI_DIR/app.js" "$BACKUP_DIR/app.js.bak"
[ -f "$UI_DIR/nginx-standalone.conf" ] && cp "$UI_DIR/nginx-standalone.conf" "$BACKUP_DIR/nginx-standalone.conf.bak"

echo
echo "=== 3. Write Wazuh live API server ==="

cat > "$API_DIR/server.js" <<'NODE'
const http = require('http');
const https = require('https');
const fs = require('fs');

const PORT = Number(process.env.PORT || 8099);

const INDEXER_CONFIG = process.env.INDEXER_CONFIG || '/config/opensearch_dashboards.yml';
const WAZUH_CONFIG = process.env.WAZUH_CONFIG || '/config/wazuh.yml';

const insecureAgent = new https.Agent({ rejectUnauthorized: false });

function now() {
  return new Date().toISOString();
}

function safeError(error) {
  return error && error.message ? error.message : String(error);
}

function readFile(path) {
  try {
    return fs.readFileSync(path, 'utf8');
  } catch {
    return '';
  }
}

function extractQuotedOrPlain(text, key) {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const re = new RegExp(`^\\s*${escaped}\\s*:\\s*["']?([^"'\n]+)["']?\\s*$`, 'm');
  const m = text.match(re);
  return m ? m[1].trim() : '';
}

function parseIndexerConfig() {
  const text = readFile(INDEXER_CONFIG);
  const hostsMatch = text.match(/opensearch\.hosts\s*:\s*\[\s*["']([^"']+)["']/);
  return {
    host: hostsMatch ? hostsMatch[1] : 'https://cybersoc-platform-wazuh-indexer-1:9200',
    username: extractQuotedOrPlain(text, 'opensearch.username'),
    password: extractQuotedOrPlain(text, 'opensearch.password'),
  };
}

function parseWazuhConfig() {
  const text = readFile(WAZUH_CONFIG);
  const url = extractQuotedOrPlain(text, 'url');
  const port = extractQuotedOrPlain(text, 'port') || '55000';
  const username = extractQuotedOrPlain(text, 'username');
  const password = extractQuotedOrPlain(text, 'password');

  return {
    baseUrl: `${url}:${port}`,
    username,
    password,
  };
}

function requestJson(url, options = {}) {
  return new Promise((resolve) => {
    const target = new URL(url);
    const lib = target.protocol === 'https:' ? https : http;

    const req = lib.request({
      method: options.method || 'GET',
      hostname: target.hostname,
      port: target.port,
      path: `${target.pathname}${target.search}`,
      headers: options.headers || {},
      agent: target.protocol === 'https:' ? insecureAgent : undefined,
      timeout: options.timeout || 8000,
    }, (res) => {
      let body = '';
      res.on('data', (chunk) => {
        body += chunk.toString();
      });
      res.on('end', () => {
        let json = null;
        try {
          json = body ? JSON.parse(body) : null;
        } catch {
          json = null;
        }
        resolve({
          ok: res.statusCode >= 200 && res.statusCode < 300,
          status: res.statusCode,
          body,
          json,
        });
      });
    });

    req.on('timeout', () => {
      req.destroy(new Error('request timeout'));
    });

    req.on('error', (error) => {
      resolve({
        ok: false,
        status: 0,
        error: safeError(error),
        body: '',
        json: null,
      });
    });

    if (options.body) {
      req.write(options.body);
    }

    req.end();
  });
}

function basicAuth(user, pass) {
  return `Basic ${Buffer.from(`${user}:${pass}`).toString('base64')}`;
}

async function indexerGet(path) {
  const cfg = parseIndexerConfig();
  const url = `${cfg.host}${path}`;
  return requestJson(url, {
    headers: {
      Authorization: basicAuth(cfg.username, cfg.password),
      Accept: 'application/json',
    },
  });
}

async function getWazuhToken() {
  const cfg = parseWazuhConfig();
  const response = await requestJson(`${cfg.baseUrl}/security/user/authenticate`, {
    headers: {
      Authorization: basicAuth(cfg.username, cfg.password),
      Accept: 'application/json',
    },
  });

  const token = response.json?.data?.token || response.json?.token || null;

  return {
    ok: response.ok && Boolean(token),
    status: response.status,
    token,
    error: response.error,
  };
}

async function wazuhGet(path) {
  const cfg = parseWazuhConfig();
  const auth = await getWazuhToken();

  if (!auth.ok) {
    return {
      ok: false,
      status: auth.status,
      error: auth.error || 'Wazuh API authentication failed',
      json: null,
      body: '',
    };
  }

  return requestJson(`${cfg.baseUrl}${path}`, {
    headers: {
      Authorization: `Bearer ${auth.token}`,
      Accept: 'application/json',
    },
  });
}

function envelope(data, warnings = []) {
  return {
    success: true,
    generatedAt: now(),
    freshness: {
      status: warnings.length ? 'partial' : 'live',
      warnings,
    },
    sourceServices: ['wazuh-indexer', 'wazuh-manager-api'],
    data,
  };
}

function countValue(json) {
  if (!json) return 0;
  if (typeof json.count === 'number') return json.count;
  if (typeof json.hits?.total?.value === 'number') return json.hits.total.value;
  if (typeof json.hits?.total === 'number') return json.hits.total;
  return 0;
}

async function buildOverview() {
  const warnings = [];

  const cluster = await indexerGet('/_cluster/health');
  if (!cluster.ok) warnings.push(`Indexer cluster health failed HTTP ${cluster.status || 0}: ${cluster.error || cluster.body?.slice(0, 120) || ''}`);

  const indices = await indexerGet('/_cat/indices/wazuh-alerts-*?format=json&s=index');
  if (!indices.ok) warnings.push(`Wazuh alert indices check failed HTTP ${indices.status || 0}`);

  const count24h = await indexerGet('/wazuh-alerts-*/_count?q=timestamp:>now-24h');
  if (!count24h.ok) warnings.push(`24h alert count failed HTTP ${count24h.status || 0}`);

  const count7d = await indexerGet('/wazuh-alerts-*/_count?q=timestamp:>now-7d');
  if (!count7d.ok) warnings.push(`7d alert count failed HTTP ${count7d.status || 0}`);

  const latest = await indexerGet('/wazuh-alerts-*/_search?size=10&sort=timestamp:desc');
  if (!latest.ok) warnings.push(`Latest alerts search failed HTTP ${latest.status || 0}`);

  const agents = await wazuhGet('/agents?limit=10&sort=-dateAdd');
  if (!agents.ok) warnings.push(`Wazuh agents API failed HTTP ${agents.status || 0}: ${agents.error || ''}`);

  const agentSummary = await wazuhGet('/agents/summary/status');
  if (!agentSummary.ok) warnings.push(`Wazuh agent status summary failed HTTP ${agentSummary.status || 0}`);

  const latestHits = latest.json?.hits?.hits || [];
  const latestAlerts = latestHits.map((hit) => {
    const s = hit._source || {};
    return {
      id: hit._id,
      timestamp: s.timestamp || null,
      ruleId: s.rule?.id || null,
      ruleLevel: s.rule?.level || null,
      ruleDescription: s.rule?.description || null,
      agentName: s.agent?.name || null,
      agentId: s.agent?.id || null,
      location: s.location || null,
    };
  });

  const agentItems = agents.json?.data?.affected_items || agents.json?.data?.items || [];

  return envelope({
    indexer: {
      status: cluster.json?.status || null,
      numberOfNodes: cluster.json?.number_of_nodes || null,
      activeShards: cluster.json?.active_shards || null,
      httpStatus: cluster.status,
    },
    indices: {
      pattern: 'wazuh-alerts-*',
      count: Array.isArray(indices.json) ? indices.json.length : 0,
      names: Array.isArray(indices.json) ? indices.json.slice(0, 10).map((i) => i.index) : [],
    },
    alerts: {
      last24h: countValue(count24h.json),
      last7d: countValue(count7d.json),
      latest: latestAlerts,
    },
    agents: {
      summary: agentSummary.json?.data || agentSummary.json || null,
      latest: agentItems.map((a) => ({
        id: a.id,
        name: a.name,
        ip: a.ip,
        status: a.status,
        version: a.version,
        os: a.os?.name || null,
        lastKeepAlive: a.lastKeepAlive || null,
      })),
    },
    links: {
      wazuhDashboard: 'http://10.50.35.186:5601/',
      grafana: 'http://10.50.35.186:3002/',
    },
  }, warnings);
}

async function handle(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'no-store');

  try {
    if (req.url === '/health' || req.url === '/wazuh-live-api/health') {
      const cfgIndexer = parseIndexerConfig();
      const cfgWazuh = parseWazuhConfig();
      res.end(JSON.stringify(envelope({
        service: 'wazuh-live-api',
        indexerHost: cfgIndexer.host,
        wazuhApiHost: cfgWazuh.baseUrl,
        credentialsLoaded: Boolean(cfgIndexer.username && cfgIndexer.password && cfgWazuh.username && cfgWazuh.password),
      })));
      return;
    }

    if (req.url === '/overview' || req.url === '/wazuh-live-api/overview') {
      const data = await buildOverview();
      res.end(JSON.stringify(data));
      return;
    }

    if (req.url === '/alerts' || req.url === '/wazuh-live-api/alerts') {
      const latest = await indexerGet('/wazuh-alerts-*/_search?size=50&sort=timestamp:desc');
      const warnings = latest.ok ? [] : [`Latest alerts failed HTTP ${latest.status}`];
      res.end(JSON.stringify(envelope({
        latest: (latest.json?.hits?.hits || []).map((hit) => hit._source || {}),
      }, warnings)));
      return;
    }

    if (req.url === '/agents' || req.url === '/wazuh-live-api/agents') {
      const agents = await wazuhGet('/agents?limit=100&sort=name');
      const warnings = agents.ok ? [] : [`Agents API failed HTTP ${agents.status}: ${agents.error || ''}`];
      res.end(JSON.stringify(envelope({
        agents: agents.json?.data?.affected_items || [],
        total: agents.json?.data?.total_affected_items || 0,
      }, warnings)));
      return;
    }

    res.statusCode = 404;
    res.end(JSON.stringify({ success: false, generatedAt: now(), error: 'Route not found' }));
  } catch (error) {
    res.statusCode = 500;
    res.end(JSON.stringify({
      success: false,
      generatedAt: now(),
      freshness: { status: 'error', warnings: [safeError(error)] },
      error: safeError(error),
    }));
  }
}

http.createServer(handle).listen(PORT, '0.0.0.0', () => {
  console.log(`wazuh-live-api listening on ${PORT}`);
});
NODE

echo
echo "=== 4. Write Wazuh live API compose ==="

cat > "$API_COMPOSE" <<YAML
services:
  wazuh-live-api:
    image: ${NODE_IMAGE}
    container_name: ${API_CONTAINER}
    restart: unless-stopped
    working_dir: /app
    command: ["node", "/app/server.js"]
    environment:
      PORT: "8099"
      INDEXER_CONFIG: "/config/opensearch_dashboards.yml"
      WAZUH_CONFIG: "/config/wazuh.yml"
    volumes:
      - ./wazuh-live-api:/app:ro
      - ./wazuh-dashboard-config/opensearch_dashboards.yml:/config/opensearch_dashboards.yml:ro
      - ./wazuh-dashboard-config/wazuh/wazuh.yml:/config/wazuh.yml:ro
    networks:
      - cybersoc_network

networks:
  cybersoc_network:
    external: true
    name: ${NETWORK}
YAML

echo
echo "=== 5. Patch 8088 Nginx to proxy /wazuh-live-api/ ==="

if [ ! -f "$UI_DIR/nginx-standalone.conf" ]; then
  echo "ERROR: Missing $UI_DIR/nginx-standalone.conf"
  exit 1
fi

if ! grep -q "wazuh-live-api" "$UI_DIR/nginx-standalone.conf"; then
  awk '
  /location \/api\/ \{/ && !done {
    print "    location /wazuh-live-api/ {"
    print "      proxy_pass http://cybersoc-wazuh-live-api:8099/;"
    print "      proxy_http_version 1.1;"
    print "      proxy_set_header Host $host;"
    print "      proxy_set_header X-Real-IP $remote_addr;"
    print "      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;"
    print "      proxy_set_header X-Forwarded-Proto $scheme;"
    print "      proxy_connect_timeout 10s;"
    print "      proxy_send_timeout 60s;"
    print "      proxy_read_timeout 60s;"
    print "    }"
    print ""
    done=1
  }
  { print }
  ' "$UI_DIR/nginx-standalone.conf" > /tmp/nginx-standalone.conf.new

  mv /tmp/nginx-standalone.conf.new "$UI_DIR/nginx-standalone.conf"
fi

echo
echo "=== 6. Patch UI app.js to include live Wazuh endpoint and cards ==="

if [ ! -f "$UI_DIR/app.js" ]; then
  echo "ERROR: Missing $UI_DIR/app.js"
  exit 1
fi

if ! grep -q "wazuhLive" "$UI_DIR/app.js"; then
  sed -i "/wazuh: '\/api\/soc\/wazuh-console'/a\  wazuhLive: '/wazuh-live-api/overview'," "$UI_DIR/app.js" || true
fi

cat > "$UI_DIR/live-wazuh-panel.js" <<'JS'
(function () {
  async function getLive() {
    try {
      const r = await fetch('/wazuh-live-api/overview', { headers: { Accept: 'application/json' } });
      return await r.json();
    } catch (e) {
      return { success: false, error: e.message };
    }
  }

  function h(x) {
    return String(x ?? '').replace(/[&<>"']/g, (m) => ({
      '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;'
    }[m]));
  }

  function c(title, value, detail, status) {
    return `
      <div class="kpi">
        <div class="label">${h(title)}</div>
        <div class="value">${h(value)}</div>
        <div class="small">${h(detail || '')}</div>
        <div style="margin-top:10px"><span class="badge ${status === 'good' ? 'good' : status === 'bad' ? 'bad' : 'warn'}">${h(status || 'partial')}</span></div>
      </div>
    `;
  }

  async function renderLivePanel() {
    const root = document.getElementById('live-wazuh-panel');
    if (!root) return;

    root.innerHTML = '<div class="empty">Loading live Wazuh data...</div>';

    const payload = await getLive();
    const d = payload.data || {};
    const alerts = d.alerts || {};
    const agents = d.agents || {};
    const indexer = d.indexer || {};
    const indices = d.indices || {};

    const warnings = payload.freshness?.warnings || [];

    root.innerHTML = `
      <section class="hero">
        <div class="eyebrow">Live Wazuh Data</div>
        <h2>Real-Time Wazuh SIEM Summary</h2>
        <p>Data is queried server-side from Wazuh Indexer and Wazuh Manager API. Secrets are not exposed to the browser.</p>
      </section>

      <section class="grid cols-4">
        ${c('Indexer Cluster', indexer.status || 'unknown', `Nodes: ${indexer.numberOfNodes ?? 'N/A'}`, indexer.status === 'green' || indexer.status === 'yellow' ? 'good' : 'warn')}
        ${c('wazuh-alerts-* Indices', indices.count ?? 0, 'Real index count from Wazuh Indexer', Number(indices.count || 0) > 0 ? 'good' : 'warn')}
        ${c('Alerts Last 24h', alerts.last24h ?? 0, 'Real count from wazuh-alerts-*', Number(alerts.last24h || 0) > 0 ? 'good' : 'warn')}
        ${c('Alerts Last 7d', alerts.last7d ?? 0, 'Real count from wazuh-alerts-*', Number(alerts.last7d || 0) > 0 ? 'good' : 'warn')}
      </section>

      <section class="grid cols-2" style="margin-top:18px">
        <div class="table-card">
          <table>
            <thead><tr><th>Latest Alert</th><th>Agent</th><th>Level</th><th>Time</th></tr></thead>
            <tbody>
              ${(alerts.latest || []).slice(0, 10).map(a => `
                <tr>
                  <td>${h(a.ruleDescription || a.ruleId || 'N/A')}</td>
                  <td>${h(a.agentName || a.agentId || 'N/A')}</td>
                  <td>${h(a.ruleLevel ?? 'N/A')}</td>
                  <td>${h(a.timestamp || 'N/A')}</td>
                </tr>
              `).join('') || '<tr><td colspan="4">No live Wazuh alerts found.</td></tr>'}
            </tbody>
          </table>
        </div>

        <div class="table-card">
          <table>
            <thead><tr><th>Agent</th><th>Status</th><th>IP</th><th>OS</th></tr></thead>
            <tbody>
              ${(agents.latest || []).slice(0, 10).map(a => `
                <tr>
                  <td>${h(a.name || a.id || 'N/A')}</td>
                  <td>${h(a.status || 'N/A')}</td>
                  <td>${h(a.ip || 'N/A')}</td>
                  <td>${h(a.os || 'N/A')}</td>
                </tr>
              `).join('') || '<tr><td colspan="4">No Wazuh agents returned by API.</td></tr>'}
            </tbody>
          </table>
        </div>
      </section>

      ${warnings.length ? `<div class="empty" style="margin-top:18px"><h3>Live Data Warnings</h3><p>${h(warnings.join('; '))}</p></div>` : ''}
    `;
  }

  window.renderLiveWazuhPanel = renderLivePanel;
})();
JS

if ! grep -q "live-wazuh-panel.js" "$UI_DIR/index.html"; then
  sed -i 's#<script src="/app.js"></script>#<script src="/live-wazuh-panel.js"></script>\n  <script src="/app.js"></script>#' "$UI_DIR/index.html"
fi

if ! grep -q "live-wazuh-panel" "$UI_DIR/app.js"; then
  cat >> "$UI_DIR/app.js" <<'JS'

/* Live Wazuh dashboard panel injection */
(function () {
  const originalRender = window.render;
  if (typeof originalRender === 'function') {
    window.render = function () {
      originalRender();
      const content = document.getElementById('content');
      if (content && (location.hash === '' || location.hash === '#mission' || location.hash === '#wazuh')) {
        if (!document.getElementById('live-wazuh-panel')) {
          content.insertAdjacentHTML('afterbegin', '<div id="live-wazuh-panel"></div>');
        }
        if (window.renderLiveWazuhPanel) window.renderLiveWazuhPanel();
      }
    };
  }
})();
JS
fi

echo
echo "=== 7. Start Wazuh live API and restart 8088 UI ==="

docker rm -f "$API_CONTAINER" 2>/dev/null || true
docker compose -f "$API_COMPOSE" up -d

sleep 8

docker restart "$UI_CONTAINER" || true

sleep 8

echo
echo "=== 8. Verify live API ==="

curl -s -i http://127.0.0.1:8088/wazuh-live-api/health | head -40 || true
echo
curl -s http://127.0.0.1:8088/wazuh-live-api/overview | head -c 2000 || true
echo

echo
echo "=== 9. Write verification script ==="

cat > verify-wazuh-live-dashboard.sh <<'VERIFY'
#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

OUT_DIR="reports/wazuh-live-dashboard"
mkdir -p "$OUT_DIR"

LOG="$OUT_DIR/verify-wazuh-live-dashboard-latest.log"
SUMMARY="$OUT_DIR/verify-wazuh-live-dashboard-summary.txt"

exec > >(tee -a "$LOG") 2>&1

PASS=0
WARN=0
FAIL=0

pass(){ echo "PASS: $1"; PASS=$((PASS+1)); }
warn(){ echo "WARN: $1"; WARN=$((WARN+1)); }
fail(){ echo "FAIL: $1"; FAIL=$((FAIL+1)); }

echo "============================================================"
echo "Verify Wazuh Live Dashboard"
echo "============================================================"

if docker ps --format '{{.Names}}' | grep -qx cybersoc-wazuh-live-api; then
  pass "Wazuh live API container is running"
else
  fail "Wazuh live API container is not running"
fi

if docker ps --format '{{.Names}}' | grep -qx cybersoc-siem-soar-wazuh-ui; then
  pass "8088 SIEM/SOAR UI container is running"
else
  fail "8088 SIEM/SOAR UI container is not running"
fi

CODE_UI="$(curl -s -o /tmp/live-ui.out -w "%{http_code}" http://127.0.0.1:8088/ || true)"
echo "UI HTTP $CODE_UI"
[ "$CODE_UI" = "200" ] && pass "8088 UI responds" || fail "8088 UI failed"

CODE_HEALTH="$(curl -s -o /tmp/live-health.out -w "%{http_code}" http://127.0.0.1:8088/wazuh-live-api/health || true)"
echo "Live API health HTTP $CODE_HEALTH"
[ "$CODE_HEALTH" = "200" ] && pass "Live API health responds" || fail "Live API health failed"

CODE_OVERVIEW="$(curl -s -o /tmp/live-overview.out -w "%{http_code}" http://127.0.0.1:8088/wazuh-live-api/overview || true)"
echo "Live API overview HTTP $CODE_OVERVIEW"
[ "$CODE_OVERVIEW" = "200" ] && pass "Live API overview responds" || fail "Live API overview failed"

if grep -q '"indexer"' /tmp/live-overview.out; then
  pass "Overview includes indexer data"
else
  warn "Overview does not include indexer data"
fi

if grep -q '"alerts"' /tmp/live-overview.out; then
  pass "Overview includes alert data section"
else
  warn "Overview does not include alerts section"
fi

if grep -q '"agents"' /tmp/live-overview.out; then
  pass "Overview includes agents section"
else
  warn "Overview does not include agents section"
fi

if grep -RniE 'password|token|secret' siem-soar-wazuh-ui wazuh-live-api 2>/dev/null | grep -vi 'password not\|tokens are not\|credentialsLoaded\|password:' >/tmp/live-secret-scan.out; then
  warn "Potential sensitive terms found. Review /tmp/live-secret-scan.out"
else
  pass "No obvious frontend-exposed secrets found"
fi

cat > "$SUMMARY" <<SUMMARY
Wazuh Live Dashboard verification

PASS: $PASS
WARN: $WARN
FAIL: $FAIL

UI:
http://10.50.35.186:8088/

Live API:
http://10.50.35.186:8088/wazuh-live-api/overview

Wazuh Dashboard:
http://10.50.35.186:5601/

Log:
$LOG
SUMMARY

cat "$SUMMARY"

[ "$FAIL" -eq 0 ] || exit 1
VERIFY

chmod +x verify-wazuh-live-dashboard.sh

echo
echo "=== 10. Verify ==="
./verify-wazuh-live-dashboard.sh || true

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Deployment completed."
echo
echo "Open:"
echo "http://10.50.35.186:8088/"
echo
echo "Live API:"
echo "http://10.50.35.186:8088/wazuh-live-api/overview"
echo
echo "Log:"
echo "$LATEST"
echo "Backup:"
echo "$BACKUP_DIR"
echo "============================================================"
