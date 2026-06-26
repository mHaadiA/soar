const client = require('prom-client');

// Dedicated registry so the app's metrics are isolated and easy to expose/reset.
const register = new client.Registry();
register.setDefaultLabels({ app: 'cybersoc-backend' });

// Default Node/process metrics (event loop lag, GC, memory, CPU, ...).
client.collectDefaultMetrics({ register });

const httpRequestDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10],
  registers: [register]
});

const eventsIngestedTotal = new client.Counter({
  name: 'cybersoc_events_ingested_total',
  help: 'Total security events ingested',
  labelNames: ['source'],
  registers: [register]
});

const correlatedAlertsTotal = new client.Counter({
  name: 'cybersoc_correlated_alerts_total',
  help: 'Total correlated alerts raised by the detection engine',
  labelNames: ['type', 'severity'],
  registers: [register]
});

const playbookExecutionsTotal = new client.Counter({
  name: 'cybersoc_playbook_executions_total',
  help: 'Total playbook executions',
  labelNames: ['status'],
  registers: [register]
});

// Low-cardinality route label: prefer the mount path (e.g. /api/incidents) so
// per-resource ids never explode the label space.
function routeLabel(req) {
  return req.baseUrl || req.path || 'unknown';
}

// Express middleware: time every request and record method/route/status.
function httpMetricsMiddleware(req, res, next) {
  const endTimer = httpRequestDuration.startTimer();
  res.on('finish', () => {
    endTimer({ method: req.method, route: routeLabel(req), status_code: res.statusCode });
  });
  next();
}

// Safe increment helpers (never throw into business logic).
function recordEventIngested(source = 'unknown') {
  try { eventsIngestedTotal.inc({ source }); } catch { /* metrics must never break ingestion */ }
}

function recordCorrelatedAlert(type = 'unknown', severity = 'unknown') {
  try { correlatedAlertsTotal.inc({ type, severity }); } catch { /* noop */ }
}

function recordPlaybookExecution(status = 'unknown') {
  try { playbookExecutionsTotal.inc({ status }); } catch { /* noop */ }
}

module.exports = {
  register,
  httpRequestDuration,
  eventsIngestedTotal,
  correlatedAlertsTotal,
  playbookExecutionsTotal,
  httpMetricsMiddleware,
  recordEventIngested,
  recordCorrelatedAlert,
  recordPlaybookExecution
};
