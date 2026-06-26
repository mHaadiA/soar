#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/fix-digital-twin-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/fix-digital-twin-$TS.log"
LATEST="$OUT_DIR/fix-digital-twin-latest.log"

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
echo "Fix CyberSOC Digital Twin workspace"
echo "============================================================"

echo
echo "=== 1. Add backend endpoint: GET /api/soc/digital-twin ==="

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

if "router.get('/digital-twin'" in s or 'router.get("/digital-twin"' in s:
    print("Digital Twin endpoint already exists.")
else:
    block = r"""
// Digital Twin: operational model of CyberSOC telemetry -> detection -> response lifecycle.
// Uses only real available data and honest partial/missing states.
router.get('/digital-twin', async (req, res) => {
  const generatedAt = new Date().toISOString();
  const sourceViews = [];
  const warnings = [];

  async function safeQuery(label, sql) {
    try {
      sourceViews.push(label);
      const rows = await db.raw(sql);
      if (Array.isArray(rows?.rows)) return rows.rows;
      if (Array.isArray(rows)) return rows;
      return [];
    } catch (error) {
      warnings.push(`${label}: ${error.message}`);
      return [];
    }
  }

  try {
    const eventRows = await safeQuery(
      'threat_events',
      "select count(*)::int as events_24h, max(timestamp) as last_event_at from threat_events where timestamp > now() - interval '24 hours'"
    );

    const alertRows = await safeQuery(
      'alerts',
      "select count(*)::int as alerts_24h from alerts where created_at > now() - interval '24 hours'"
    );

    const incidentRows = await safeQuery(
      'incidents',
      "select count(*)::int as open_incidents from incidents where coalesce(status,'open') not in ('closed','resolved')"
    );

    const sourceRows = await safeQuery(
      'vw_log_source_ingestion_health',
      "select source_name, source_type, parser_status, health_status, events_24h, last_event_at from vw_log_source_ingestion_health order by events_24h desc nulls last limit 20"
    );

    const assetRows = await safeQuery(
      'vw_ui_asset_inventory',
      "select asset_name, asset_type, ip, criticality, health_status, parser_status, events_24h from vw_ui_asset_inventory order by criticality, events_24h desc nulls last limit 20"
    );

    const parserRows = await safeQuery(
      'vw_parser_quality_summary',
      "select * from vw_parser_quality_summary order by events_24h desc nulls last limit 20"
    );

    const integrationRows = await safeQuery(
      'vw_soc_integration_config_status',
      "select integration_name, integration_type, status, health_state, warning from vw_soc_integration_config_status order by integration_name limit 30"
    );

    const events24h = Number(eventRows?.[0]?.events_24h || 0);
    const alerts24h = Number(alertRows?.[0]?.alerts_24h || 0);
    const openIncidents = Number(incidentRows?.[0]?.open_incidents || 0);
    const lastEventAt = eventRows?.[0]?.last_event_at || null;

    const nodes = [
      { id: 'telemetry', label: 'Telemetry Sources', type: 'stage', status: sourceRows.length ? 'partial' : 'empty', count: sourceRows.length },
      { id: 'collection', label: 'Log / Event Collection', type: 'stage', status: events24h > 0 ? 'fresh' : 'empty', count: events24h },
      { id: 'parsing', label: 'Normalization + Parsing', type: 'stage', status: parserRows.length ? 'partial' : 'missing', count: parserRows.length },
      { id: 'enrichment', label: 'Enrichment', type: 'stage', status: 'partial', count: 0 },
      { id: 'detection', label: 'Detection + Correlation', type: 'stage', status: alerts24h > 0 ? 'fresh' : 'empty', count: alerts24h },
      { id: 'alert_queue', label: 'Alert Queue', type: 'stage', status: alerts24h > 0 ? 'fresh' : 'empty', count: alerts24h },
      { id: 'triage', label: 'Triage', type: 'stage', status: 'partial', count: 0 },
      { id: 'case_creation', label: 'Case Creation', type: 'stage', status: 'partial', count: openIncidents },
      { id: 'incident', label: 'Incident Confirmation', type: 'stage', status: openIncidents > 0 ? 'watch' : 'empty', count: openIncidents },
      { id: 'response', label: 'Response Decision', type: 'stage', status: 'approval_required', count: 0 },
      { id: 'closure', label: 'Closure + Lessons Learned', type: 'stage', status: 'partial', count: 0 }
    ];

    const edges = [
      ['telemetry', 'collection'],
      ['collection', 'parsing'],
      ['parsing', 'enrichment'],
      ['enrichment', 'detection'],
      ['detection', 'alert_queue'],
      ['alert_queue', 'triage'],
      ['triage', 'case_creation'],
      ['case_creation', 'incident'],
      ['incident', 'response'],
      ['response', 'closure']
    ].map(([source, target], index) => ({
      id: `edge-${index + 1}`,
      source,
      target,
      label: 'SOC lifecycle flow'
    }));

    const recommendations = [];

    if (events24h === 0) {
      recommendations.push('No events in last 24 hours. Verify telemetry forwarding, syslog listeners, Wazuh agents, and retention.');
    }

    if (!sourceRows.length) {
      recommendations.push('No source health view data available. Verify vw_log_source_ingestion_health or source register setup.');
    }

    if (!parserRows.length) {
      recommendations.push('Parser quality data is missing or unavailable. Verify parser quality views and Day 25 data quality setup.');
    }

    if (!integrationRows.length) {
      recommendations.push('Integration registry is missing. Run POST /api/soc/admin/register-integrations.');
    }

    return res.json({
      success: true,
      generatedAt,
      freshness: {
        status: warnings.length ? 'partial' : (events24h > 0 ? 'fresh' : 'empty'),
        lastEventAt,
        warnings
      },
      sourceViews,
      sourceServices: ['backend', 'postgres'],
      data: {
        summary: {
          events24h,
          alerts24h,
          openIncidents,
          sources: sourceRows.length,
          assets: assetRows.length,
          integrations: integrationRows.length,
          lastEventAt
        },
        nodes,
        edges,
        sources: sourceRows,
        assets: assetRows,
        parserQuality: parserRows,
        integrations: integrationRows,
        recommendations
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
        summary: {},
        nodes: [],
        edges: [],
        recommendations: ['Digital Twin failed to load. Review backend logs.']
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
    print("Inserted /digital-twin endpoint.")
PY

node -c "$SOC_ROUTE"

echo
echo "=== 2. Create DigitalTwin workspace component ==="

mkdir -p src/components/Modules/soc

cat > src/components/Modules/soc/DigitalTwin.tsx <<'TSX'
import { useEffect, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  Boxes,
  Database,
  GitBranch,
  Network,
  RefreshCw,
  ShieldCheck,
  Workflow,
} from 'lucide-react';

type Freshness = {
  status?: string;
  lastEventAt?: string | null;
  warnings?: string[];
};

type DigitalTwinNode = {
  id: string;
  label: string;
  type: string;
  status: string;
  count: number;
};

type DigitalTwinData = {
  summary?: Record<string, unknown>;
  nodes?: DigitalTwinNode[];
  edges?: { id: string; source: string; target: string; label?: string }[];
  sources?: Record<string, unknown>[];
  assets?: Record<string, unknown>[];
  parserQuality?: Record<string, unknown>[];
  integrations?: Record<string, unknown>[];
  recommendations?: string[];
};

type DigitalTwinResponse = {
  success: boolean;
  generatedAt: string;
  freshness?: Freshness;
  sourceViews?: string[];
  sourceServices?: string[];
  data?: DigitalTwinData;
  error?: string;
};

function statusClass(status?: string) {
  switch ((status || '').toLowerCase()) {
    case 'fresh':
    case 'healthy':
    case 'configured':
      return 'border-emerald-400/30 bg-emerald-400/10 text-emerald-200';
    case 'watch':
    case 'partial':
    case 'approval_required':
      return 'border-amber-400/30 bg-amber-400/10 text-amber-200';
    case 'error':
    case 'critical':
      return 'border-red-400/30 bg-red-400/10 text-red-200';
    case 'missing':
    case 'empty':
    case 'not_configured':
    default:
      return 'border-slate-500/30 bg-slate-500/10 text-slate-300';
  }
}

function asText(value: unknown) {
  if (value === null || value === undefined || value === '') return '-';
  if (typeof value === 'object') return JSON.stringify(value);
  return String(value);
}

function KpiCard({
  label,
  value,
  icon: Icon,
}: {
  label: string;
  value: unknown;
  icon: typeof Activity;
}) {
  return (
    <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4 shadow-lg">
      <div className="flex items-center justify-between">
        <p className="text-xs uppercase tracking-[0.18em] text-slate-500">{label}</p>
        <Icon className="h-4 w-4 text-cyan-300" />
      </div>
      <div className="mt-3 text-2xl font-bold text-white">{asText(value)}</div>
    </div>
  );
}

export default function DigitalTwin() {
  const [payload, setPayload] = useState<DigitalTwinResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  async function load() {
    setLoading(true);
    setError('');

    try {
      const response = await fetch('/api/soc/digital-twin', {
        headers: { Accept: 'application/json' },
        credentials: 'include',
      });

      const json = (await response.json()) as DigitalTwinResponse;

      if (!response.ok || !json.success) {
        throw new Error(json.error || `Digital Twin API failed with HTTP ${response.status}`);
      }

      setPayload(json);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Digital Twin failed to load');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, []);

  const data = payload?.data || {};
  const summary = data.summary || {};
  const nodes = data.nodes || [];
  const sources = data.sources || [];
  const assets = data.assets || [];
  const integrations = data.integrations || [];
  const recommendations = data.recommendations || [];
  const freshness = payload?.freshness || {};

  return (
    <main className="min-h-screen bg-slate-950 px-6 py-6 text-slate-100">
      <section className="rounded-3xl border border-cyan-400/20 bg-gradient-to-br from-slate-900 via-slate-950 to-cyan-950/30 p-6 shadow-2xl">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-xs uppercase tracking-[0.3em] text-cyan-300">CyberSOC Digital Twin</p>
            <h1 className="mt-2 text-3xl font-bold text-white">Operational Lifecycle Twin</h1>
            <p className="mt-2 max-w-4xl text-sm text-slate-400">
              Real-time model of telemetry collection, parsing, enrichment, detection, alerting, triage, case handling,
              incident response, and improvement loop. No fake topology or map data is displayed.
            </p>
          </div>

          <button
            onClick={() => void load()}
            className="inline-flex items-center gap-2 rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950"
          >
            <RefreshCw className="h-4 w-4" />
            Refresh
          </button>
        </div>

        <div className="mt-5 flex flex-wrap gap-2 text-xs">
          <span className={`rounded-full border px-3 py-1 ${statusClass(freshness.status)}`}>
            Freshness: {freshness.status || 'unknown'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Generated: {payload?.generatedAt || '-'}
          </span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
            Last event: {freshness.lastEventAt || 'none'}
          </span>
        </div>

        {loading ? (
          <div className="mt-8 rounded-2xl border border-white/10 bg-slate-900/70 p-6 text-slate-300">
            Loading Digital Twin...
          </div>
        ) : error ? (
          <div className="mt-8 rounded-2xl border border-red-400/30 bg-red-500/10 p-6 text-red-200">
            {error}
          </div>
        ) : (
          <>
            <div className="mt-6 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              <KpiCard label="Events 24h" value={summary.events24h} icon={Activity} />
              <KpiCard label="Alerts 24h" value={summary.alerts24h} icon={AlertTriangle} />
              <KpiCard label="Open Incidents" value={summary.openIncidents} icon={ShieldCheck} />
              <KpiCard label="Telemetry Sources" value={summary.sources} icon={Network} />
              <KpiCard label="Assets Modeled" value={summary.assets} icon={Boxes} />
              <KpiCard label="Integrations" value={summary.integrations} icon={GitBranch} />
              <KpiCard label="Source Views" value={(payload?.sourceViews || []).length} icon={Database} />
              <KpiCard label="Twin Mode" value={freshness.status || 'partial'} icon={Workflow} />
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <div className="mb-4 flex items-center justify-between">
                <div>
                  <h2 className="text-xl font-bold text-white">SOC Lifecycle Flow</h2>
                  <p className="text-sm text-slate-400">
                    Telemetry to lessons learned. Counts and statuses are based on real available data.
                  </p>
                </div>
              </div>

              <div className="grid gap-3 lg:grid-cols-4">
                {nodes.map((node, index) => (
                  <div
                    key={node.id}
                    className="relative rounded-2xl border border-white/10 bg-slate-950/60 p-4"
                  >
                    <div className="flex items-center justify-between gap-3">
                      <div className="flex h-8 w-8 items-center justify-center rounded-full bg-cyan-400/15 text-sm font-bold text-cyan-200">
                        {index + 1}
                      </div>
                      <span className={`rounded-full border px-2 py-1 text-[10px] uppercase ${statusClass(node.status)}`}>
                        {node.status}
                      </span>
                    </div>
                    <div className="mt-4 text-base font-semibold text-white">{node.label}</div>
                    <div className="mt-2 text-xs text-slate-400">Count / evidence: {node.count}</div>
                  </div>
                ))}
              </div>
            </section>

            <div className="mt-6 grid gap-5 xl:grid-cols-3">
              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Telemetry Sources</h2>
                <p className="mb-4 text-sm text-slate-400">Top sources from ingestion health.</p>
                <div className="space-y-2">
                  {sources.length ? sources.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="font-semibold text-cyan-200">{asText(row.source_name || row.source || row.name)}</div>
                      <div className="mt-1 text-xs text-slate-400">
                        Type: {asText(row.source_type)} | Events 24h: {asText(row.events_24h)} | Health: {asText(row.health_status)}
                      </div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      No source health data available. Verify log source register and ingestion health view.
                    </div>
                  )}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Asset Intelligence</h2>
                <p className="mb-4 text-sm text-slate-400">Assets connected to the operational twin.</p>
                <div className="space-y-2">
                  {assets.length ? assets.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="font-semibold text-cyan-200">{asText(row.asset_name || row.name)}</div>
                      <div className="mt-1 text-xs text-slate-400">
                        IP: {asText(row.ip)} | Type: {asText(row.asset_type)} | Criticality: {asText(row.criticality)}
                      </div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      No asset inventory data available. Verify Asset Management setup.
                    </div>
                  )}
                </div>
              </section>

              <section className="rounded-2xl border border-white/10 bg-slate-900/70 p-5">
                <h2 className="text-lg font-bold text-white">Integration Truthfulness</h2>
                <p className="mb-4 text-sm text-slate-400">Configured, partial, and not-configured integrations.</p>
                <div className="space-y-2">
                  {integrations.length ? integrations.slice(0, 8).map((row, index) => (
                    <div key={index} className="rounded-xl border border-white/10 bg-slate-950/60 p-3 text-sm">
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-semibold text-cyan-200">{asText(row.integration_name)}</span>
                        <span className={`rounded-full border px-2 py-1 text-[10px] uppercase ${statusClass(String(row.status))}`}>
                          {asText(row.status)}
                        </span>
                      </div>
                      <div className="mt-1 text-xs text-slate-400">{asText(row.warning)}</div>
                    </div>
                  )) : (
                    <div className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      Integration registry not available. Run POST /api/soc/admin/register-integrations.
                    </div>
                  )}
                </div>
              </section>
            </div>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-lg font-bold text-white">Recommended Actions</h2>
              <div className="mt-3 grid gap-2">
                {recommendations.length ? recommendations.map((item, index) => (
                  <div key={index} className="rounded-xl border border-cyan-400/20 bg-cyan-400/10 p-3 text-sm text-cyan-100">
                    {item}
                  </div>
                )) : (
                  <div className="rounded-xl border border-emerald-400/20 bg-emerald-400/10 p-3 text-sm text-emerald-100">
                    No critical Digital Twin recommendations at this time.
                  </div>
                )}
              </div>
            </section>

            <section className="mt-6 rounded-2xl border border-white/10 bg-slate-900/70 p-5">
              <h2 className="text-lg font-bold text-white">Source / Freshness Evidence</h2>
              <div className="mt-3 flex flex-wrap gap-2 text-xs">
                {(payload?.sourceViews || []).map((view) => (
                  <span key={view} className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-slate-300">
                    {view}
                  </span>
                ))}
              </div>
              {(freshness.warnings || []).length ? (
                <div className="mt-4 space-y-2">
                  {(freshness.warnings || []).map((warning, index) => (
                    <div key={index} className="rounded-xl border border-amber-400/30 bg-amber-500/10 p-3 text-sm text-amber-200">
                      {warning}
                    </div>
                  ))}
                </div>
              ) : null}
            </section>
          </>
        )}
      </section>
    </main>
  );
}
TSX

echo
echo "=== 3. Try to mount DigitalTwin component in active SOC routing ==="

python3 - <<'PY'
from pathlib import Path
import re

component_import = "import DigitalTwin from './components/Modules/soc/DigitalTwin';"
candidates = [
    Path("src/App.tsx"),
    Path("src/components/Modules/soc/SocWorkspace.tsx"),
    Path("src/components/Layout/Sidebar.tsx"),
]

changed = []

for p in candidates:
    if not p.exists():
        continue

    s = p.read_text()
    original = s

    # App.tsx route/switch style patch
    if p.name == "App.tsx":
        if "DigitalTwin" not in s:
            # Add import after other imports.
            lines = s.splitlines()
            insert_at = 0
            for i, line in enumerate(lines):
                if line.strip().startswith("import "):
                    insert_at = i + 1
            lines.insert(insert_at, component_import)
            s = "\n".join(lines)

        # Common activeModule switch patterns.
        replacements = [
            ("case 'digital_twin':", "case 'digital_twin':"),
            ("case 'digital-twin':", "case 'digital-twin':"),
            ("case 'digitalTwin':", "case 'digitalTwin':"),
        ]

        if "<DigitalTwin" not in s:
            # Insert before default case in switch if possible.
            m = re.search(r"(\s*default\s*:)", s)
            if m:
                s = s[:m.start()] + "\n      case 'digital-twin':\n      case 'digital_twin':\n      case 'digitalTwin':\n        return <DigitalTwin />;\n" + s[m.start():]

    # SocWorkspace map style patch.
    if p.name == "SocWorkspace.tsx":
        if "DigitalTwin" not in s:
            lines = s.splitlines()
            insert_at = 0
            for i, line in enumerate(lines):
                if line.strip().startswith("import "):
                    insert_at = i + 1
            # relative path from soc folder
            lines.insert(insert_at, "import DigitalTwin from './DigitalTwin';")
            s = "\n".join(lines)

        if "digital-twin" in s and "DigitalTwin" in s and "<DigitalTwin" not in s:
            # leave if route object needs manual handling
            pass

        # Object map insertion.
        map_patterns = [
            r"(const\s+\w+\s*=\s*\{)",
            r"(const\s+\w+Workspaces\s*=\s*\{)",
            r"(const\s+\w+Modules\s*=\s*\{)",
        ]

        if "'digital-twin'" not in s and '"digital-twin"' not in s:
            for pat in map_patterns:
                if re.search(pat, s):
                    s = re.sub(pat, r"\1\n  'digital-twin': DigitalTwin,\n  digital_twin: DigitalTwin,", s, count=1)
                    break

    if s != original:
        p.write_text(s)
        changed.append(str(p))

print("Changed routing files:")
for c in changed:
    print(c)
if not changed:
    print("No route file changed automatically. If Digital Twin remains blank, manually map digital-twin to <DigitalTwin />.")
PY

echo
echo "=== 4. Build frontend ==="
npm run build

echo
echo "=== 5. Backend targeted tests ==="
cd backend
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/soc.test.js src/server.test.js --runInBand

cd /home/sajjad/cybersoc-platform

echo
echo "=== 6. Rebuild frontend/backend ==="
$COMPOSE up -d --build backend frontend

echo "Waiting for services..."
sleep 20

echo
echo "=== 7. Verify Digital Twin API ==="
curl -k -s -o /tmp/digital-twin.out \
  -w "GET /api/soc/digital-twin HTTP %{http_code}\n" \
  https://127.0.0.1/api/soc/digital-twin || true

head -c 1200 /tmp/digital-twin.out || true
echo

echo
echo "=== 8. Verify frontend bundle contains Digital Twin content ==="
docker exec cybersoc-platform-frontend-1 sh -lc '
grep -Rni "Operational Lifecycle Twin\|CyberSOC Digital Twin\|Telemetry Sources" /usr/share/nginx/html 2>/dev/null | head -50 || true
'

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Digital Twin fix completed."
echo "Review log: $LATEST"
echo
echo "Now open https://10.50.35.186/ and press Ctrl+F5."
echo "Click Digital Twin. It should no longer be blank."
echo "============================================================"
