#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/register-integrations-endpoint-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/register-integrations-endpoint-$TS.log"
LATEST="$OUT_DIR/register-integrations-endpoint-latest.log"

exec > >(tee -a "$LOG") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

SOC_ROUTE="backend/src/routes/soc.js"

echo "============================================================"
echo "Add /api/soc/admin/register-integrations endpoint"
echo "============================================================"

if [ ! -f "$SOC_ROUTE" ]; then
  echo "ERROR: $SOC_ROUTE not found"
  exit 1
fi

cp "$SOC_ROUTE" "$BACKUP_DIR/soc.js.bak"

echo
echo "=== 1. Patch backend/src/routes/soc.js ==="

python3 - <<'PY'
from pathlib import Path

p = Path("backend/src/routes/soc.js")
s = p.read_text()
original = s

if "router.post('/admin/register-integrations'" in s or 'router.post("/admin/register-integrations"' in s:
    print("Route already exists in soc.js")
else:
    block = r"""
// Admin endpoint: register/update CyberSOC integrations without exposing secrets.
// Mounted under /api/soc/admin/register-integrations by the parent /api/soc route.
router.post('/admin/register-integrations', async (req, res) => {
  const { Pool } = require('pg');

  const pool = new Pool({
    host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
    port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
    user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
    password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
    database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
  });

  const generatedAt = new Date().toISOString();

  const hasAny = (...keys) => keys.some((key) => Boolean(process.env[key]));

  const integrations = [
    {
      integration_id: 'backend',
      integration_name: 'CyberSOC Backend',
      integration_type: 'api',
      base_url: process.env.BACKEND_PUBLIC_URL || 'http://backend:3001',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Core CyberSOC backend API.',
    },
    {
      integration_id: 'api-shim',
      integration_name: 'CyberSOC API Shim',
      integration_type: 'api',
      base_url: process.env.API_SHIM_PUBLIC_URL || 'http://api-shim:3101',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Frontend/API compatibility shim.',
    },
    {
      integration_id: 'postgres',
      integration_name: 'CyberSOC PostgreSQL',
      integration_type: 'database',
      base_url: 'postgres:5432',
      status: 'configured',
      health_state: 'healthy',
      secret_required: true,
      secret_configured: hasAny('POSTGRES_PASSWORD', 'DB_PASSWORD'),
      warning: null,
      notes: 'Primary CyberSOC operational database. Credentials are never returned to frontend.',
    },
    {
      integration_id: 'redis',
      integration_name: 'Redis',
      integration_type: 'cache_queue',
      base_url: 'redis:6379',
      status: 'configured',
      health_state: 'unknown',
      secret_required: false,
      secret_configured: false,
      warning: 'Container health should be verified separately.',
      notes: 'Cache/queue service where enabled.',
    },
    {
      integration_id: 'grafana',
      integration_name: 'Grafana',
      integration_type: 'dashboard',
      base_url: process.env.GRAFANA_URL || 'http://10.50.35.186:3002',
      status: 'configured',
      health_state: 'healthy',
      secret_required: false,
      secret_configured: false,
      warning: null,
      notes: 'Grafana is used for drill-down analytics, not as the primary SOC UI.',
    },
    {
      integration_id: 'wazuh-manager',
      integration_name: 'Wazuh Manager',
      integration_type: 'endpoint_security',
      base_url: process.env.WAZUH_API_URL || 'https://10.50.35.186:55000',
      status: hasAny('WAZUH_API_URL', 'WAZUH_API_USER', 'WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? 'configured' : 'partial',
      health_state: hasAny('WAZUH_API_URL', 'WAZUH_API_USER', 'WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? 'watch' : 'partial',
      secret_required: true,
      secret_configured: hasAny('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN'),
      warning: hasAny('WAZUH_API_PASSWORD', 'WAZUH_API_TOKEN') ? null : 'Wazuh API secret is not configured in backend environment; show container/status data only.',
      notes: 'Wazuh should be used for endpoint/server/AD telemetry and agent onboarding.',
    },
    {
      integration_id: 'wazuh-indexer',
      integration_name: 'Wazuh Indexer',
      integration_type: 'search_index',
      base_url: process.env.WAZUH_INDEXER_URL || 'https://10.50.35.186:9200',
      status: hasAny('WAZUH_INDEXER_URL', 'WAZUH_INDEXER_USER', 'WAZUH_INDEXER_PASSWORD') ? 'configured' : 'partial',
      health_state: 'watch',
      secret_required: true,
      secret_configured: hasAny('WAZUH_INDEXER_PASSWORD'),
      warning: hasAny('WAZUH_INDEXER_PASSWORD') ? null : 'Indexer credentials not configured in backend environment.',
      notes: 'Wazuh index/search data source.',
    },
    {
      integration_id: 'thehive',
      integration_name: 'TheHive',
      integration_type: 'case_management',
      base_url: process.env.THEHIVE_URL || null,
      status: hasAny('THEHIVE_URL', 'THEHIVE_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasAny('THEHIVE_URL', 'THEHIVE_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasAny('THEHIVE_API_KEY'),
      warning: hasAny('THEHIVE_URL', 'THEHIVE_API_KEY') ? null : 'TheHive URL/API key not configured.',
      notes: 'Case management integration. Do not expose API key to frontend.',
    },
    {
      integration_id: 'cortex',
      integration_name: 'Cortex',
      integration_type: 'enrichment',
      base_url: process.env.CORTEX_URL || null,
      status: hasAny('CORTEX_URL', 'CORTEX_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasAny('CORTEX_URL', 'CORTEX_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasAny('CORTEX_API_KEY'),
      warning: hasAny('CORTEX_URL', 'CORTEX_API_KEY') ? null : 'Cortex URL/API key not configured.',
      notes: 'Observable enrichment and analyzer integration.',
    },
    {
      integration_id: 'misp',
      integration_name: 'MISP',
      integration_type: 'threat_intel',
      base_url: process.env.MISP_URL || null,
      status: hasAny('MISP_URL', 'MISP_API_KEY') ? 'configured' : 'not_configured',
      health_state: hasAny('MISP_URL', 'MISP_API_KEY') ? 'watch' : 'not_configured',
      secret_required: true,
      secret_configured: hasAny('MISP_API_KEY'),
      warning: hasAny('MISP_URL', 'MISP_API_KEY') ? null : 'MISP URL/API key not configured.',
      notes: 'Threat intelligence and IOC lifecycle integration.',
    },
    {
      integration_id: 'prometheus',
      integration_name: 'Prometheus',
      integration_type: 'metrics',
      base_url: process.env.PROMETHEUS_URL || null,
      status: hasAny('PROMETHEUS_URL') ? 'configured' : 'not_configured',
      health_state: hasAny('PROMETHEUS_URL') ? 'watch' : 'not_configured',
      secret_required: false,
      secret_configured: false,
      warning: hasAny('PROMETHEUS_URL') ? null : 'Prometheus endpoint not configured.',
      notes: 'Optional infrastructure metrics integration.',
    },
    {
      integration_id: 'fortianalyzer',
      integration_name: 'FortiAnalyzer / Fortinet',
      integration_type: 'syslog_source',
      base_url: 'syslog://10.50.35.186:5514',
      status: 'configured',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Confirm FortiAnalyzer/FortiGate forwarding and parser mapping.',
      notes: 'Firewall logs should arrive through CyberSOC syslog receiver.',
    },
    {
      integration_id: 'waf',
      integration_name: 'WAF',
      integration_type: 'syslog_source',
      base_url: 'syslog://10.50.35.186:5514',
      status: 'configured',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Confirm WAF forwarding and parser mapping.',
      notes: 'WAF logs should arrive through CyberSOC syslog receiver.',
    },
    {
      integration_id: 'identity-ad',
      integration_name: 'Active Directory / Windows Events',
      integration_type: 'identity',
      base_url: 'wazuh://agents-or-winlogbeat',
      status: 'partial',
      health_state: 'watch',
      secret_required: false,
      secret_configured: false,
      warning: 'Requires Wazuh agents / Winlogbeat / Windows event forwarding.',
      notes: 'Identity threat monitoring source.',
    },
  ];

  const client = await pool.connect();

  try {
    await client.query('begin');

    await client.query(`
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
      )
    `);

    for (const item of integrations) {
      await client.query(
        `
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
        values ($1,$2,$3,$4,$5,$6,$7,$8,now(),$9,$10,now())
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
          updated_at = now()
        `,
        [
          item.integration_id,
          item.integration_name,
          item.integration_type,
          item.base_url,
          item.status,
          item.health_state,
          item.secret_required,
          item.secret_configured,
          item.warning,
          item.notes,
        ]
      );
    }

    await client.query(`
      create or replace view vw_soc_integration_config_status as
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
      order by
        case status
          when 'configured' then 1
          when 'partial' then 2
          when 'not_configured' then 3
          else 4
        end,
        integration_name
    `);

    const result = await client.query(`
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
        warning,
        notes,
        updated_at
      from vw_soc_integration_config_status
    `);

    await client.query('commit');

    return res.json({
      success: true,
      generatedAt,
      message: 'CyberSOC integration registry created/updated successfully.',
      freshness: {
        status: 'fresh',
        warnings: result.rows
          .filter((row) => row.warning)
          .map((row) => `${row.integration_name}: ${row.warning}`),
      },
      sourceViews: ['soc_integration_config', 'vw_soc_integration_config_status'],
      data: {
        registered: result.rowCount,
        integrations: result.rows,
      },
    });
  } catch (error) {
    try {
      await client.query('rollback');
    } catch (_) {}

    return res.status(500).json({
      success: false,
      generatedAt,
      error: 'Failed to register CyberSOC integrations.',
      detail: error instanceof Error ? error.message : String(error),
    });
  } finally {
    client.release();
    await pool.end().catch(() => {});
  }
});

router.get('/admin/integration-config', async (req, res) => {
  const { Pool } = require('pg');

  const pool = new Pool({
    host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
    port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
    user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
    password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
    database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
  });

  const generatedAt = new Date().toISOString();

  try {
    const result = await pool.query(`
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
      from vw_soc_integration_config_status
    `);

    return res.json({
      success: true,
      generatedAt,
      freshness: {
        status: result.rowCount > 0 ? 'fresh' : 'empty',
        warnings: [],
      },
      sourceViews: ['vw_soc_integration_config_status'],
      data: {
        integrations: result.rows,
      },
    });
  } catch (error) {
    return res.status(404).json({
      success: false,
      generatedAt,
      freshness: {
        status: 'missing',
        warnings: ['Integration registry has not been created yet. Run POST /api/soc/admin/register-integrations.'],
      },
      sourceViews: ['vw_soc_integration_config_status'],
      data: {
        integrations: [],
      },
      error: error instanceof Error ? error.message : String(error),
    });
  } finally {
    await pool.end().catch(() => {});
  }
});
"""

    marker = "module.exports = router;"
    idx = s.find(marker)
    if idx == -1:
        raise SystemExit("Could not find module.exports = router; in soc.js")

    s = s[:idx] + block + "\n" + s[idx:]
    p.write_text(s)
    print("Inserted register-integrations routes into soc.js")

PY

echo
echo "=== 2. Syntax check ==="
node -c "$SOC_ROUTE"

echo
echo "=== 3. Run targeted SOC tests ==="
cd backend
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/soc.test.js --runInBand

echo
echo "=== 4. Run backend tests ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

cd /home/sajjad/cybersoc-platform

echo
echo "=== 5. Rebuild backend/frontend ==="
$COMPOSE up -d --build backend frontend

echo "Waiting for services..."
sleep 20

echo
echo "=== 6. Verify endpoint through Nginx HTTPS ==="
curl -k -s -o /tmp/register-integrations.out \
  -w "POST /api/soc/admin/register-integrations HTTP %{http_code}\n" \
  -X POST \
  -H "Content-Type: application/json" \
  https://127.0.0.1/api/soc/admin/register-integrations || true

echo "--- body preview ---"
head -c 1200 /tmp/register-integrations.out || true
echo

echo
echo "=== 7. Verify config endpoint ==="
curl -k -s -o /tmp/integration-config.out \
  -w "GET /api/soc/admin/integration-config HTTP %{http_code}\n" \
  https://127.0.0.1/api/soc/admin/integration-config || true

echo "--- body preview ---"
head -c 1200 /tmp/integration-config.out || true
echo

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Done."
echo "Endpoint added:"
echo "POST /api/soc/admin/register-integrations"
echo "GET  /api/soc/admin/integration-config"
echo
echo "Review log:"
echo "$LATEST"
echo "============================================================"
