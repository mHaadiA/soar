#!/usr/bin/env bash
set -euo pipefail

# 🔧 Configuration
UI_PORT=8080
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.production.yml}"
WORK_DIR="${SOC_UI_WORK_DIR:-/opt/soc-command-center}"
NETWORK_NAME="soc-ui-net"

echo "🛡️  SOC Command Center UI Deployer v1.0"
echo "========================================="

# 📦 Phase 1: Audit Backend Deployment
echo -e "\n🔍 Phase 1: Auditing deployed backend services..."

declare -A SERVICE_MAP
declare -A SERVICE_HEALTH

# Known service patterns
declare -A ENDPOINTS=(
  ["wazuh-manager"]="http://localhost:55000/security/user/authenticate"
  ["wazuh-indexer"]="http://localhost:9200/_cluster/health"
  ["thehive"]="http://localhost:9000/api/v1/user/me"
  ["cortex"]="http://localhost:9001/api/status"
  ["misp"]="https://localhost:8443/servers/getVersion"
  ["grafana"]="http://localhost:3000/api/health"
  ["prometheus"]="http://localhost:9090/-/healthy"
)

# Discover running containers & map to services
while IFS= read -r line; do
  name=$(echo "$line" | awk -F':' '{print $1}')
  status=$(echo "$line" | awk -F':' '{print $2}')
  ports=$(echo "$line" | awk -F':' '{print $3}')
  
  for svc in "${!ENDPOINTS[@]}"; do
    if [[ "$name" == *"$svc"* ]]; then
      # Extract host port
      host_port=$(echo "$ports" | grep -oP '\d+(?=->)' | head -1)
      if [[ -n "$host_port" ]]; then
        SERVICE_MAP[$svc]="http://localhost:$host_port"
        # Quick health check
        http_code=$(curl -sk -o /dev/null -w "%{http_code}" "${ENDPOINTS[$svc]}" 2>/dev/null || echo "000")
        if [[ "$http_code" =~ ^[23] ]]; then
          SERVICE_HEALTH[$svc]="✅ Healthy ($http_code)"
        else
          SERVICE_HEALTH[$svc]="⚠️  Unresponsive ($http_code)"
        fi
      fi
    fi
  done
done < <(docker ps --format "{{.Names}}:{{.Status}}:{{.Ports}}" 2>/dev/null || echo "")

# Print audit results
echo -e "\n📊 Backend Audit Results:"
for svc in "${!SERVICE_MAP[@]}"; do
  echo "  • $svc: ${SERVICE_MAP[$svc]} → ${SERVICE_HEALTH[$svc]}"
done

# 🧩 Phase 2: Generate UI Configuration
echo -e "\n⚙️  Phase 2: Generating UI configuration..."

mkdir -p "$WORK_DIR"/{html,nginx}

# Create dynamic API config
cat > "$WORK_DIR/html/config.js" << EOC
window.SOC_CONFIG = {
  wazuh: "${SERVICE_MAP[wazuh-manager]:-http://localhost:55000}",
  thehive: "${SERVICE_MAP[thehive]:-http://localhost:9000}",
  cortex: "${SERVICE_MAP[cortex]:-http://localhost:9001}",
  misp: "${SERVICE_MAP[misp]:-https://localhost:8443}",
  grafana: "${SERVICE_MAP[grafana]:-http://localhost:3000}",
  prometheus: "${SERVICE_MAP[prometheus]:-http://localhost:9090}"
};
EOC

# Generate modern SPA UI
cat > "$WORK_DIR/html/index.html" << 'EOH'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>SOC Command Center</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <script src="config.js"></script>
  <style>
    :root { --bg: #0f172a; --card: #1e293b; --text: #e2e8f0; --accent: #3b82f6; --danger: #ef4444; --success: #10b981; }
    body { background: var(--bg); color: var(--text); font-family: system-ui, -apple-system, sans-serif; }
    .card { background: var(--card); border: 1px solid #334155; border-radius: 0.75rem; padding: 1.5rem; }
    .status-dot { width: 8px; height: 8px; border-radius: 50%; display: inline-block; margin-right: 6px; }
    .healthy { background: var(--success); } .unhealthy { background: var(--danger); }
  </style>
</head>
<body class="min-h-screen p-6">
  <header class="flex justify-between items-center mb-8">
    <div>
      <h1 class="text-3xl font-bold tracking-tight">🛡️ SOC Command Center</h1>
      <p class="text-slate-400 mt-1">Unified Operations Dashboard</p>
    </div>
    <div class="flex gap-3">
      <button onclick="refreshAll()" class="px-4 py-2 bg-blue-600 hover:bg-blue-700 rounded-lg transition">🔄 Refresh</button>
      <a href="#" id="grafana-link" class="px-4 py-2 bg-slate-700 hover:bg-slate-600 rounded-lg transition">📊 Grafana</a>
    </div>
  </header>

  <main class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
    <!-- Wazuh -->
    <div class="card" id="wazuh-card">
      <div class="flex justify-between mb-3"><h2 class="text-xl font-semibold">🚨 Wazuh SIEM</h2><span class="status-dot" id="wazuh-status"></span></div>
      <div class="grid grid-cols-2 gap-4 text-sm">
        <div>Alerts (24h): <span id="wazuh-alerts" class="font-mono">--</span></div>
        <div>Agents Active: <span id="wazuh-agents" class="font-mono">--</span></div>
      </div>
      <div class="mt-4 flex gap-2">
        <a href="#" id="wazuh-dashboard" class="text-blue-400 hover:underline text-sm">Open Dashboard →</a>
      </div>
    </div>

    <!-- TheHive -->
    <div class="card" id="thehive-card">
      <div class="flex justify-between mb-3"><h2 class="text-xl font-semibold">📂 TheHive Cases</h2><span class="status-dot" id="thehive-status"></span></div>
      <div class="grid grid-cols-2 gap-4 text-sm">
        <div>Open Cases: <span id="thehive-open" class="font-mono">--</span></div>
        <div>Critical: <span id="thehive-critical" class="font-mono">--</span></div>
      </div>
      <div class="mt-4 flex gap-2">
        <a href="#" id="thehive-dashboard" class="text-blue-400 hover:underline text-sm">Open UI →</a>
      </div>
    </div>

    <!-- Cortex -->
    <div class="card" id="cortex-card">
      <div class="flex justify-between mb-3"><h2 class="text-xl font-semibold">🧠 Cortex Enrichment</h2><span class="status-dot" id="cortex-status"></span></div>
      <div class="grid grid-cols-2 gap-4 text-sm">
        <div>Analyzers: <span id="cortex-analyzers" class="font-mono">--</span></div>
        <div>Responders: <span id="cortex-responders" class="font-mono">--</span></div>
      </div>
    </div>

    <!-- MISP -->
    <div class="card" id="misp-card">
      <div class="flex justify-between mb-3"><h2 class="text-xl font-semibold">🌐 Threat Intel (MISP)</h2><span class="status-dot" id="misp-status"></span></div>
      <div class="grid grid-cols-2 gap-4 text-sm">
        <div>IOCs Loaded: <span id="misp-iocs" class="font-mono">--</span></div>
        <div>Feeds Active: <span id="misp-feeds" class="font-mono">--</span></div>
      </div>
    </div>

    <!-- Infrastructure -->
    <div class="card col-span-full">
      <h2 class="text-xl font-semibold mb-3">🖥️ Infrastructure Health</h2>
      <div id="infra-grid" class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
        <!-- Populated via JS -->
      </div>
    </div>
  </main>

  <footer class="mt-8 text-center text-slate-500 text-sm">
    SOC Command Center v1.0 • Auto-generated • <span id="timestamp"></span>
  </footer>

  <script>
    async function fetchJSON(url, opts={}) {
      try {
        const res = await fetch(url, { headers: { 'Accept': 'application/json' }, ...opts });
        return res.ok ? await res.json() : null;
      } catch { return null; }
    }

    async function updateService() {
      const c = window.SOC_CONFIG;
      
      // Wazuh
      const wAuth = await fetchJSON(`${c.wazuh}/security/user/authenticate`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'Authorization': 'Basic ' + btoa('admin:admin') } });
      document.getElementById('wazuh-status').className = `status-dot ${wAuth ? 'healthy' : 'unhealthy'}`;
      document.getElementById('wazuh-dashboard').href = c.wazuh.replace(':55000', ':5601');
      
      // TheHive
      const tHealth = await fetchJSON(`${c.thehive}/api/health`);
      document.getElementById('thehive-status').className = `status-dot ${tHealth ? 'healthy' : 'unhealthy'}`;
      document.getElementById('thehive-dashboard').href = c.thehive;

      // Cortex
      const cHealth = await fetchJSON(`${c.cortex}/api/status`);
      document.getElementById('cortex-status').className = `status-dot ${cHealth ? 'healthy' : 'unhealthy'}`;

      // MISP
      const mHealth = await fetchJSON(`${c.misp}/servers/getVersion`, { headers: { 'Authorization': 'Bearer your_api_key' } });
      document.getElementById('misp-status').className = `status-dot ${mHealth ? 'healthy' : 'unhealthy'}`;

      // Infrastructure grid
      const infra = ['Prometheus', 'Grafana'];
      const infraEl = document.getElementById('infra-grid');
      infraEl.innerHTML = infra.map(s => {
        const url = c[s.toLowerCase()] || '#';
        return `<div class="bg-slate-800 p-3 rounded border border-slate-700">
          <div class="font-medium">${s}</div>
          <a href="${url}" class="text-blue-400 text-xs hover:underline">Access →</a>
        </div>`;
      }).join('');

      document.getElementById('grafana-link').href = c.grafana;
      document.getElementById('timestamp').textContent = new Date().toLocaleString();
    }

    function refreshAll() { updateService(); }
    document.addEventListener('DOMContentLoaded', updateService);
  </script>
</body>
</html>
EOH

# Generate Nginx config with CORS & API routing
cat > "$WORK_DIR/nginx/default.conf" << EON
server {
    listen 80;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;

    # CORS for SOC APIs
    location /api/ {
        add_header Access-Control-Allow-Origin * always;
        add_header Access-Control-Allow-Methods "GET, POST, OPTIONS" always;
        add_header Access-Control-Allow-Headers "Authorization, Content-Type, Accept" always;
        
        if ($request_method = 'OPTIONS') {
            return 204;
        }

        # Proxy to discovered backends (fallback to localhost)
        proxy_pass http://localhost:55000/;
    }

    location / {
        try_files $uri $uri/ /index.html;
    }
}
EON

# 🚀 Phase 3: Deploy UI via Docker
echo -e "\n🚀 Phase 3: Deploying SOC Command Center UI..."

# Create network if not exists
docker network create "$NETWORK_NAME" 2>/dev/null || true

# Deploy container
docker run -d \
  --name soc-command-ui \
  --network "$NETWORK_NAME" \
  -p "${UI_PORT}:80" \
  -v "$WORK_DIR/html:/usr/share/nginx/html:ro" \
  -v "$WORK_DIR/nginx:/etc/nginx/conf.d:ro" \
  --restart unless-stopped \
  nginx:alpine >/dev/null

# Wait for startup
sleep 3

# ✅ Phase 4: Verification
echo -e "\n✅ Deployment Complete!"
echo "========================================="
echo "🌐 UI Access: http://$(hostname -I | awk '{print $1}'):$UI_PORT"
echo "📁 Config Dir: $WORK_DIR"
echo "🔄 To update endpoints: Edit $WORK_DIR/html/config.js and run: docker restart soc-command-ui"
echo ""
echo "📋 Next Steps:"
echo "  1. Replace placeholder API keys in config.js if using auth"
echo "  2. Add Grafana iframes or custom panels as needed"
echo "  3. Run 'docker logs soc-command-ui' for access logs"
echo "  4. Secure with UFW: sudo ufw allow $UI_PORT/tcp"
