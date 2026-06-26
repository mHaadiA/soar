const http = require('http');
const url = require('url');
const knex = require('/app/node_modules/knex');

const db = knex({
  client: 'pg',
  connection: {
    host: process.env.POSTGRES_HOST || 'postgres',
    port: Number(process.env.POSTGRES_PORT || 5432),
    user: process.env.POSTGRES_USER,
    password: process.env.POSTGRES_PASSWORD,
    database: process.env.POSTGRES_DB
  },
  pool: { min: 0, max: 20 }
});

function send(res, status, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    'Content-Type': 'application/json',
    'Cache-Control': 'no-store, no-cache, must-revalidate, max-age=0',
    'Access-Control-Allow-Origin': '*'
  });
  res.end(body);
}

async function handleThreats(req, res) {
  const q = url.parse(req.url, true).query;
  const limit = Math.min(parseInt(q.limit || q.pageSize || q.take || '200', 10) || 200, 500);

  const rows = await db('threat_events')
    .select(
      'id',
      'timestamp',
      'severity',
      'type',
      'source',
      'destination',
      'description',
      'status',
      'indicators'
    )
    .orderBy('timestamp', 'desc')
    .limit(limit);

  send(res, 200, {
    success: true,
    data: rows,
    threats: rows,
    count: rows.length
  });
}

async function handleExecutiveMetrics(req, res) {
  const counts = await db.raw(`
    select
      (select count(*)::bigint from threat_events) as threat_events,
      (select count(*)::bigint from threat_events where timestamp > now() - interval '24 hours') as events_24h,
      (select count(*)::bigint from alerts) as alerts,
      (select count(*)::bigint from alerts where status = 'open') as open_alerts,
      (select count(*)::bigint from alerts where severity = 'critical') as critical_alerts,
      (select count(*)::bigint from integrations where status = 'connected') as connected_integrations,
      (select count(*)::bigint from incidents) as incidents
  `);

  const c = counts.rows[0];

  const metrics = [
    {
      id: 'metric-threat-events',
      metricName: 'Threat Events',
      metricType: 'security',
      value: Number(c.threat_events || 0),
      targetValue: 0,
      unit: 'events',
      trend: 'up',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    },
    {
      id: 'metric-events-24h',
      metricName: 'Events Last 24h',
      metricType: 'operational',
      value: Number(c.events_24h || 0),
      targetValue: 0,
      unit: 'events',
      trend: 'up',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    },
    {
      id: 'metric-open-alerts',
      metricName: 'Open Alerts',
      metricType: 'security',
      value: Number(c.open_alerts || 0),
      targetValue: 0,
      unit: 'alerts',
      trend: 'up',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    },
    {
      id: 'metric-critical-alerts',
      metricName: 'Critical Alerts',
      metricType: 'security',
      value: Number(c.critical_alerts || 0),
      targetValue: 0,
      unit: 'alerts',
      trend: 'up',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    },
    {
      id: 'metric-integrations',
      metricName: 'Connected Integrations',
      metricType: 'operational',
      value: Number(c.connected_integrations || 0),
      targetValue: 1,
      unit: 'integrations',
      trend: 'stable',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    },
    {
      id: 'metric-incidents',
      metricName: 'Incidents',
      metricType: 'operational',
      value: Number(c.incidents || 0),
      targetValue: 0,
      unit: 'incidents',
      trend: 'stable',
      periodStart: new Date(Date.now() - 86400000).toISOString(),
      periodEnd: new Date().toISOString()
    }
  ];

  send(res, 200, {
    success: true,
    data: metrics,
    metrics
  });
}

async function handle(req, res) {
  try {
    const path = url.parse(req.url).pathname;

    if (path === '/api/health' || path === '/health') {
      return send(res, 200, {
        status: 'healthy',
        service: 'cybersoc-api-shim',
        timestamp: new Date().toISOString()
      });
    }

    if (path === '/api/threats') {
      return handleThreats(req, res);
    }

    if (path === '/api/executive/metrics' || path === '/api/metrics') {
      return handleExecutiveMetrics(req, res);
    }

    return send(res, 404, { error: 'shim route not found' });
  } catch (err) {
    console.error(err);
    return send(res, 500, { error: err.message });
  }
}

http.createServer(handle).listen(3101, '0.0.0.0', () => {
  console.log('CyberSOC API shim listening on 3101');
});
