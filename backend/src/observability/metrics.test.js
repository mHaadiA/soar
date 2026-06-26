const metrics = require('./metrics');

describe('metrics', () => {
  it('exposes default Node metrics and the custom app metrics', async () => {
    metrics.recordEventIngested('syslog');
    metrics.recordCorrelatedAlert('Brute Force Attack', 'high');
    metrics.recordPlaybookExecution('skipped');

    const output = await metrics.register.metrics();

    expect(output).toContain('cybersoc_events_ingested_total');
    expect(output).toContain('cybersoc_correlated_alerts_total');
    expect(output).toContain('cybersoc_playbook_executions_total');
    expect(output).toContain('http_request_duration_seconds');
    // a default Node/process metric
    expect(output).toMatch(/process_cpu_seconds_total|nodejs_eventloop/);
  });

  it('httpMetricsMiddleware times the request and calls next', () => {
    const handlers = {};
    const req = { method: 'GET', baseUrl: '/api/incidents', path: '/api/incidents/1' };
    const res = { on: (event, cb) => { handlers[event] = cb; }, statusCode: 200 };
    const next = jest.fn();

    metrics.httpMetricsMiddleware(req, res, next);
    expect(next).toHaveBeenCalledWith();

    // Simulate response completion — must not throw.
    expect(() => handlers.finish()).not.toThrow();
  });

  it('increment helpers never throw on bad input', () => {
    expect(() => metrics.recordEventIngested()).not.toThrow();
    expect(() => metrics.recordCorrelatedAlert()).not.toThrow();
    expect(() => metrics.recordPlaybookExecution()).not.toThrow();
  });
});
