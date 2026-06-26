const express = require('express');
const request = require('supertest');

const tableChain = {
  select: jest.fn(() => tableChain),
  orderBy: jest.fn(() => tableChain),
  limit: jest.fn(async () => [])
};

const mockDb = Object.assign(
  jest.fn(() => tableChain),
  {
    raw: jest.fn(async () => ({ rows: [] }))
  }
);

jest.mock('../config/database', () => mockDb);

const socRoutes = require('./soc');

function app() {
  const a = express();
  a.use('/soc', socRoutes);
  return a;
}

describe('soc routes', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('returns mission summary envelope', async () => {
    const res = await request(app()).get('/soc/mission-control');
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body).toHaveProperty('generatedAt');
    expect(res.body).toHaveProperty('freshness');
    expect(res.body).toHaveProperty('data');
  });

  it('returns reports and grafana envelopes', async () => {
    const reports = await request(app()).get('/soc/reports');
    const grafana = await request(app()).get('/soc/grafana-dashboards');
    const alerts = await request(app()).get('/soc/alerts/lifecycle');

    expect(reports.status).toBe(200);
    expect(reports.body.success).toBe(true);
    expect(Array.isArray(reports.body.data.reports)).toBe(true);

    expect(grafana.status).toBe(200);
    expect(grafana.body.success).toBe(true);
    expect(Array.isArray(grafana.body.data.dashboards)).toBe(true);

    expect(alerts.status).toBe(200);
    expect(alerts.body.success).toBe(true);
    expect(Array.isArray(alerts.body.data.alerts)).toBe(true);
  });
});
