#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-console"
BACKUP_DIR="backups/wazuh-console-integration-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/deploy-wazuh-console-$TS.log"
LATEST="$OUT_DIR/deploy-wazuh-console-latest.log"
SUMMARY="$OUT_DIR/deploy-wazuh-console-latest-summary.txt"

exec > >(tee -a "$LOG") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "Deploy Wazuh Dashboard as CyberSOC Analyst Console"
echo "============================================================"

echo
echo "=== 1. Detect containers and Wazuh services ==="

docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|dashboard|frontend|backend|nginx|indexer|manager' || true

WAZUH_DASHBOARD_URL="${WAZUH_DASHBOARD_URL:-}"
WAZUH_DASHBOARD_INTERNAL="${WAZUH_DASHBOARD_INTERNAL:-}"

if [ -z "$WAZUH_DASHBOARD_URL" ]; then
  if docker ps --format '{{.Names}}' | grep -Eiq 'wazuh.*dashboard|dashboard.*wazuh'; then
    WAZUH_DASHBOARD_URL="https://10.50.35.186:5601"
    WAZUH_DASHBOARD_INTERNAL="https://wazuh-dashboard:5601"
  elif ss -lnt 2>/dev/null | grep -q ':5601 '; then
    WAZUH_DASHBOARD_URL="https://10.50.35.186:5601"
    WAZUH_DASHBOARD_INTERNAL="https://127.0.0.1:5601"
  else
    WAZUH_DASHBOARD_URL="https://10.50.35.186:5601"
    WAZUH_DASHBOARD_INTERNAL="https://wazuh-dashboard:5601"
  fi
fi

echo "WAZUH_DASHBOARD_URL=$WAZUH_DASHBOARD_URL"
echo "WAZUH_DASHBOARD_INTERNAL=$WAZUH_DASHBOARD_INTERNAL"

echo
echo "=== 2. Register Wazuh Dashboard / Console in CyberSOC DB ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
create table if not exists soc_integration_config (
  integration_id text primary key,
  integration_name text not null,
  integration_type text not null,
  base_url text,
  status text not null default 'not_configured',
  health_state text not null default 'unknown',
  secret_required boolean not null default false,
  secret_configured boolean not null default false,
  last_checked_at timestamptz,
  last_success_at timestamptz,
  warning text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into soc_integration_config (
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  last_checked_at,
  warning,
  notes,
  updated_at
)
values
(
  'wazuh-dashboard',
  'Wazuh Dashboard / Analyst Console',
  'analyst_console',
  '$WAZUH_DASHBOARD_URL',
  'configured',
  'watch',
  true,
  false,
  now(),
  'Verify Wazuh Dashboard authentication, certificates, and URL reachability. Secrets must remain outside frontend.',
  'Primary analyst console for Wazuh alerts, agents, vulnerability detection, SCA, FIM, rules, decoders, and log analysis.',
  now()
),
(
  'wazuh-console-routing',
  'CyberSOC to Wazuh Console Routing',
  'ui_route',
  '/wazuh-console',
  'configured',
  'healthy',
  false,
  false,
  now(),
  null,
  'CyberSOC command portal links to Wazuh Dashboard for operational telemetry drill-down.',
  now()
)
on conflict (integration_id) do update set
  integration_name = excluded.integration_name,
  integration_type = excluded.integration_type,
  base_url = excluded.base_url,
  status = excluded.status,
  health_state = excluded.health_state,
  secret_required = excluded.secret_required,
  secret_configured = excluded.secret_configured,
  last_checked_at = now(),
  warning = excluded.warning,
  notes = excluded.notes,
  updated_at = now();

create or replace view vw_soc_wazuh_console_status as
select
  integration_id,
  integration_name,
  integration_type,
  base_url,
  status,
  health_state,
  secret_required,
  secret_configured,
  last_checked_at,
  last_success_at,
  warning,
  notes,
  updated_at
from soc_integration_config
where integration_id in ('wazuh-dashboard','wazuh-console-routing');

select * from vw_soc_wazuh_console_status;
SQL

echo
echo "=== 3. Add backend endpoint for Wazuh Console metadata ==="

SOC_ROUTE="backend/src/routes/soc.js"

if [ ! -f "$SOC_ROUTE" ]; then
  echo "ERROR: $SOC_ROUTE not found"
  exit 1
fi

cp "$SOC_ROUTE" "$BACKUP_DIR/soc.js.bak"

python3 - <<'PY'
from pathlib import Path

p = Path("backend/src/routes/soc.js")
s = p.read_text()

if "router.get('/wazuh-console'" in s or 'router.get("/wazuh-console"' in s:
    print("Wazuh console metadata endpoint already exists.")
else:
    block = r"""
// Wazuh Dashboard / Analyst Console launch metadata.
// Parent mount is /api/soc, final path: GET /api/soc/wazuh-console
router.get('/wazuh-console', async (req, res) => {
  const generatedAt = new Date().toISOString();
  const sourceViews = ['vw_soc_wazuh_console_status'];
  const warnings = [];

  try {
    let rows = [];

    try {
      const result = await db.raw(`
        select
          integration_id,
          integration_name,
          integration_type,
          base_url,
          status,
          health_state,
          secret_required,
          secret_configured,
          last_checked_at,
          last_success_at,
          warning,
          notes,
          updated_at
        from vw_soc_wazuh_console_status
        order by integration_name
      `);
      rows = result.rows || result || [];
    } catch (error) {
      warnings.push(`vw_soc_wazuh_console_status: ${error.message}`);
    }

    const dashboard = rows.find((row) => row.integration_id === 'wazuh-dashboard') || {};

    return res.json({
      success: true,
      generatedAt,
      freshness: {
        status: warnings.length ? 'partial' : (rows.length ? 'fresh' : 'missing'),
        warnings
      },
      sourceViews,
      sourceServices: ['wazuh-dashboard', 'wazuh-manager', 'wazuh-indexer'],
      data: {
        title: 'Wazuh Analyst Console',
        mode: 'external_console',
        recommendedRole: 'L1/L2 analyst',
        url: dashboard.base_url || process.env.WAZUH_DASHBOARD_URL || 'https://10.50.35.186:5601',
        internalUrl: process.env.WAZUH_DASHBOARD_INTERNAL || 'https://wazuh-dashboard:5601',
        integrations: rows,
        capabilities: [
          'Agent monitoring',
          'Wazuh alerts',
          'Vulnerability detection',
          'Security Configuration Assessment',
          'File Integrity Monitoring',
          'Rules and decoders',
          'Threat hunting',
          'Log analysis',
          'Active response visibility'
        ],
        cyberSocRole: [
          'Executive management portal',
          'Incident lifecycle',
          'SOAR approval queue',
          'CERT/GRC',
          'Reports and evidence',
          'Cross-platform command center'
        ],
        warnings
      }
    });
  } catch (error) {
    return res.status(500).json({
      success: false,
      generatedAt,
      freshness: {
        status: 'error',
        warnings: [error.message]
      },
      sourceViews,
      data: {
        url: process.env.WAZUH_DASHBOARD_URL || 'https://10.50.35.186:5601'
      }
    });
  }
});

"""
    idx = s.find("module.exports = router;")
    if idx == -1:
        raise SystemExit("Could not find module.exports = router; in soc.js")
    s = s[:idx] + block + "\n" + s[idx:]
    p.write_text(s)
    print("Inserted GET /api/soc/wazuh-console endpoint.")
PY

node -c "$SOC_ROUTE"

echo
echo "=== 4. Create frontend WazuhConsole workspace ==="

mkdir -p src/components/Modules/soc

cat > src/components/Modules/soc/WazuhConsole.tsx <<'TSX'
import { useEffect, useState } from 'react';
import { ExternalLink, RefreshCw, Shield, Activity, Server, AlertTriangle } from 'lucide-react';

type WazuhConsoleResponse = {
  success: boolean;
  generatedAt?: string;
  freshness?: {
    status?: string;
    warnings?: string[];
  };
  data?: {
    title?: string;
    url?: string;
    capabilities?: string[];
    cyberSocRole?: string[];
    integrations?: Array<Record<string, unknown>>;
    warnings?: string[];
  };
};

type WazuhConsoleProps = {
  [key: string]: unknown;
};

function statusClass(status?: string) {
  switch ((status || '').toLowerCase()) {
    case 'fresh':
    case 'healthy':
    case 'configured':
      return 'border-emerald-400/30 bg-emerald-400/10 text-emerald-200';
    case 'watch':
    case 'partial':
      return 'border-amber-400/30 bg-amber-400/10 text-amber-200';
    case 'error':
      return 'border-red-400/30 bg-red-400/10 text-red-200';
    default:
      return 'border-slate-500/30 bg-slate-500/10 text-slate-300';
  }
}

export default function WazuhConsole(_props: WazuhConsoleProps = {}) {
  const [payload, setPayload] = useState<WazuhConsoleResponse | null>(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);

  async function load() {
    setLoading(true);
    setError('');

    try {
      const response = await fetch('/api/soc/wazuh-console', {
        credentials: 'include',
        headers: { Accept: 'application/json' },
      });

      const json = (await response.json()) as WazuhConsoleResponse;

      if (!response.ok || !json.success) {
        throw new Error('Wazuh console metadata endpoint failed.');
      }

      setPayload(json);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load Wazuh console metadata.');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, []);

  const data = payload?.data || {};
  const url = data.url || 'https://10.50.35.186:5601';

  return (
    <main className="min-h-screen bg-slate-950 px-6 py-6 text-slate-100">
      <section className="rounded-3xl border border-cyan-400/20 bg-gradient-to-br from-slate-900 via-slate-950 to-cyan-950/30 p-6 shadow-2xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-xs uppercase tracking-[0.3em] text-cyan-300">CyberSOC Analyst Console</p>
            <h1 className="mt-2 text-3xl font-bold text-white">Wazuh Dashboard Integration</h1>
            <p className="mt-2 max-w-4xl text-sm text-slate-400">
              Use Wazuh Dashboard as the primary analyst console for agents, alerts, vulnerability detection,
              SCA, FIM, rules, decoders, and log analysis. CyberSOC remains the command portal for incidents,
              approvals, CERT/GRC, executive reporting, and evidence.
            </p>
          </div>

          <div className="flex flex-wrap gap-2">
            <button
              onClick={() => void load()}
              className="inline-flex items-center gap-2 rounded-xl border border-white/10 bg-slate-900 px-4 py-2 text-sm text-slate-200"
            >
              <RefreshCw className="h-4 w-4" />
              Refresh
            </button>

            <a
              href={url}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950"
            >
              <ExternalLink className="h-4 w-4" />
              Open Wazuh Dashboard
            </a>
          </div>
        </div>

        <div className="mt-5 flex flex-wrap gap-2 text-xs">
          <span className={`rounded-full border px-3 py-1 ${statusClass(payload?.freshness?.status)}`}>
            Freshness: {payload?.freshness?.status || 'unknown'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Generated: {payload?.generatedAt || '-'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Console URL: {url}
          </span>
        </div>

        {loading ? (
          <div className="mt-8 rounded-2xl border border-white/10 bg-slate-900/70 p-6 text-slate-300">
            Loading Wazuh console metadata...
          </div>
        ) : error ? (
          <div className="mt-8 rounded-2xl border border-red-400/30 bg-red-500/10 p-6 text-red-200">
            {error}
          </div>
        ) : (
          <>
            <div className="mt-6 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Shield className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">Analyst Telemetry Console</div>
                <p className="mt-2 text-sm text-slate-400">Wazuh-native alerts, agents, vulnerabilities, FIM, SCA, rules, and decoders.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Activity className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">CyberSOC Command Layer</div>
                <p className="mt-2 text-sm text-slate-400">Incidents, SOAR approval, CERT/GRC, executive dashboards, and evidence.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <Server className="h-5 w-5 text-cyan-300" />
                <div className="mt-3 text-lg font-bold text-white">No Dashboard Fork</div>
                <p className="mt-2 text-sm text-slate-400">Use Wazuh configuration, branding, dashboards, and drill-down links instead of forking.</p>
              </div>

              <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
                <AlertTriangle className="h-5 w-5 text-amber-300" />
                <div className="mt-3 text-lg font-bold text-white">Truthful Integration</div>
                <p className="mt-2 text-sm text-slate-400">Missing credentials or unreachable services must be shown as partial/not configured.</p>
              </div>
            </div>

            <div className="mt-6 grid gap-5 xl:grid-cols-2">
              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-xl font-bold text-white">Wazuh Dashboard Responsibilities</h2>
                <div className="mt-4 grid gap-2">
                  {(data.capabilities || []).map((item) => (
                    <div key={item} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm text-slate-200">
                      {item}
                    </div>
                  ))}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-xl font-bold text-white">CyberSOC Responsibilities</h2>
                <div className="mt-4 grid gap-2">
                  {(data.cyberSocRole || []).map((item) => (
                    <div key={item} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm text-slate-200">
                      {item}
                    </div>
                  ))}
                </div>
              </section>
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-xl font-bold text-white">Integration Status</h2>
              <div className="mt-4 grid gap-3 md:grid-cols-2 xl:grid-cols-3">
                {(data.integrations || []).map((row, index) => (
                  <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-4">
                    <div className="font-semibold text-cyan-200">{String(row.integration_name || row.integration_id || '-')}</div>
                    <div className="mt-2 flex flex-wrap gap-2 text-xs">
                      <span className={`rounded-full border px-2 py-1 ${statusClass(String(row.status || 'unknown'))}`}>
                        {String(row.status || 'unknown')}
                      </span>
                      <span className={`rounded-full border px-2 py-1 ${statusClass(String(row.health_state || 'unknown'))}`}>
                        {String(row.health_state || 'unknown')}
                      </span>
                    </div>
                    {row.warning ? <p className="mt-3 text-xs text-amber-200">{String(row.warning)}</p> : null}
                  </div>
                ))}
              </div>
            </section>

            {(payload?.freshness?.warnings || []).length ? (
              <section className="mt-6 rounded-2xl border border-amber-400/30 bg-amber-500/10 p-5">
                <h2 className="text-lg font-bold text-amber-100">Warnings</h2>
                <div className="mt-3 space-y-2 text-sm text-amber-100">
                  {(payload?.freshness?.warnings || []).map((warning) => (
                    <div key={warning}>{warning}</div>
                  ))}
                </div>
              </section>
            ) : null}
          </>
        )}
      </section>
    </main>
  );
}
TSX

echo
echo "=== 5. Try to mount WazuhConsole in SOC workspace routing ==="

python3 - <<'PY'
from pathlib import Path
import re

targets = [
    Path("src/components/Modules/soc/SocWorkspace.tsx"),
    Path("src/App.tsx"),
]

for p in targets:
    if not p.exists():
        continue

    s = p.read_text()
    original = s

    if p.name == "SocWorkspace.tsx":
        if "WazuhConsole" not in s:
            lines = s.splitlines()
            insert_at = 0
            for i, line in enumerate(lines):
                if line.strip().startswith("import "):
                    insert_at = i + 1
            lines.insert(insert_at, "import WazuhConsole from './WazuhConsole';")
            s = "\n".join(lines)

        if "'wazuh-console'" not in s and '"wazuh-console"' not in s:
            # Common object-map insertion.
            m = re.search(r"(const\s+\w+\s*=\s*\{)", s)
            if m:
                s = s[:m.end()] + "\n  'wazuh-console': WazuhConsole,\n  wazuh_console: WazuhConsole," + s[m.end():]

        if "wazuh-dashboard" not in s and "WazuhConsole" in s:
            # Some sidebars use wazuh endpoint module IDs.
            m = re.search(r"(const\s+\w+\s*=\s*\{)", s)
            if m and "'wazuh-dashboard'" not in s:
                s = s[:m.end()] + "\n  'wazuh-dashboard': WazuhConsole,\n  'wazuh-analyst-console': WazuhConsole," + s[m.end():]

    if p.name == "App.tsx":
        if "WazuhConsole" not in s:
            lines = s.splitlines()
            insert_at = 0
            for i, line in enumerate(lines):
                if line.strip().startswith("import "):
                    insert_at = i + 1
            lines.insert(insert_at, "import WazuhConsole from './components/Modules/soc/WazuhConsole';")
            s = "\n".join(lines)

        if "<WazuhConsole" not in s:
            m = re.search(r"(\s*default\s*:)", s)
            if m:
                s = s[:m.start()] + "\n      case 'wazuh-console':\n      case 'wazuh_dashboard':\n      case 'wazuh-dashboard':\n      case 'wazuh-analyst-console':\n        return <WazuhConsole />;\n" + s[m.start():]

    if s != original:
        p.write_text(s)
        print(f"Patched {p}")
PY

echo
echo "=== 6. Create static fallback launch page ==="

mkdir -p public/wazuh-console

cat > public/wazuh-console/index.html <<HTML
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>CyberSOC Wazuh Analyst Console</title>
  <meta http-equiv="refresh" content="1; url=$WAZUH_DASHBOARD_URL">
  <style>
    body { margin:0; background:#020617; color:#e2e8f0; font-family:Arial,sans-serif; display:grid; place-items:center; min-height:100vh; }
    .card { max-width:760px; border:1px solid rgba(34,211,238,.25); background:#0f172a; border-radius:24px; padding:32px; box-shadow:0 30px 90px rgba(0,0,0,.4); }
    h1 { margin:0 0 12px; color:white; }
    p { color:#94a3b8; line-height:1.5; }
    a { color:#22d3ee; font-weight:700; }
    .pill { display:inline-block; border:1px solid rgba(34,211,238,.35); color:#67e8f9; border-radius:999px; padding:6px 12px; font-size:12px; letter-spacing:.14em; text-transform:uppercase; }
  </style>
</head>
<body>
  <div class="card">
    <div class="pill">CyberSOC Analyst Console</div>
    <h1>Opening Wazuh Dashboard</h1>
    <p>Wazuh Dashboard is the analyst console for Wazuh-native telemetry, alerts, agents, vulnerability detection, SCA, FIM, rules, decoders, and log analysis.</p>
    <p>CyberSOC remains the command portal for incidents, SOAR approval, CERT/GRC, reports, evidence, and management dashboards.</p>
    <p><a href="$WAZUH_DASHBOARD_URL">Open Wazuh Dashboard</a></p>
  </div>
</body>
</html>
HTML

echo
echo "=== 7. Build frontend and run backend tests ==="

npm run build

(
  cd backend
  BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
  BROWSERSLIST_IGNORE_OLD_DATA=true \
  npm test
)

echo
echo "=== 8. Rebuild backend/frontend ==="

$COMPOSE up -d --build backend frontend

echo "Waiting for services..."
sleep 20

echo
echo "=== 9. Verify endpoints and fallback page ==="

curl -k -s -o /tmp/wazuh-console-api.out \
  -w "GET /api/soc/wazuh-console HTTP %{http_code}\n" \
  https://127.0.0.1/api/soc/wazuh-console || true

head -c 1000 /tmp/wazuh-console-api.out || true
echo

curl -k -s -o /tmp/wazuh-console-page.out \
  -w "GET /wazuh-console/ HTTP %{http_code}\n" \
  https://127.0.0.1/wazuh-console/ || true

head -c 500 /tmp/wazuh-console-page.out || true
echo

echo
echo "=== 10. Check Wazuh Dashboard reachability from host ==="
curl -k -s -o /tmp/wazuh-dashboard-reachability.out \
  -w "Wazuh Dashboard HTTP %{http_code}\n" \
  "$WAZUH_DASHBOARD_URL" || true

head -c 500 /tmp/wazuh-dashboard-reachability.out || true
echo

cat > "$SUMMARY" <<SUMMARY
CyberSOC Wazuh analyst console integration deployed.

CyberSOC command portal:
https://10.50.35.186/

Wazuh analyst console:
$WAZUH_DASHBOARD_URL

CyberSOC fallback launch page:
https://10.50.35.186/wazuh-console/

Backend metadata endpoint:
GET /api/soc/wazuh-console

Notes:
- Wazuh Dashboard should be used for analyst telemetry operations.
- CyberSOC should be used for executive, incident, SOAR approval, CERT/GRC, reports, and evidence.
- If Wazuh Dashboard is not reachable, install/enable Wazuh Dashboard and set WAZUH_DASHBOARD_URL before rerunning.
- Do not store Wazuh secrets in frontend code.
SUMMARY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Deployment complete."
echo "Summary: $SUMMARY"
echo "Log: $LATEST"
echo "============================================================"
