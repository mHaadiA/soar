const express = require('express');
const request = require('supertest');

jest.mock('../services/dataStore', () => ({
  listRows: jest.fn(async (table) => {
    const fixtures = {
      assets: [{ id: 'asset-1', name: 'Host-1', risk_score: 88 }],
      threat_events: [{ id: 'threat-1', type: 'Syslog Event', severity: 'high' }],
      honeypots: [{ id: 'hp-1', name: 'Honeypot-1', status: 'triggered' }]
    };

    return { rows: fixtures[table] || [], source: 'test' };
  }),
  findRow: jest.fn(async () => ({ row: null, source: 'test' })),
  dashboardStats: jest.fn(async () => ({
    totalThreats: 2,
    activeIncidents: 1,
    assetsMonitored: 1,
    complianceScore: 94,
    activeThreats: 1,
    honeypots: 1,
    iocs: 1,
    integrations: 1,
    alerts: 1
  }))
}));

const assetsRoutes = require('./assets');
const threatsRoutes = require('./threats');
const dashboardRoutes = require('./dashboard');
const honeypotsRoutes = require('./honeypots');
const playbooksRoutes = require('./playbooks');

function createApp() {
  const app = express();
  app.use('/assets', assetsRoutes);
  app.use('/threats', threatsRoutes);
  app.use('/dashboard', dashboardRoutes);
  app.use('/honeypots', honeypotsRoutes);
  app.use('/playbooks', playbooksRoutes);
  return app;
}

describe('basic backend routes', () => {
  it('returns the assets list payload', async () => {
    const response = await request(createApp()).get('/assets');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.assets).toHaveLength(1);
  });

  it('returns the threats list and detail payloads', async () => {
    const app = createApp();

    const listResponse = await request(app).get('/threats');
    const detailResponse = await request(app).get('/threats/123');

    expect(listResponse.status).toBe(200);
    expect(listResponse.body.success).toBe(true);
    expect(listResponse.body.threats).toHaveLength(1);
    expect(detailResponse.status).toBe(404);
    expect(detailResponse.body.threat).toBeNull();
  });

  it('returns the dashboard stats payload', async () => {
    const response = await request(createApp()).get('/dashboard/stats');

    expect(response.status).toBe(200);
    expect(response.body.totalThreats).toBe(2);
    expect(response.body.assetsMonitored).toBe(1);
    expect(response.body.complianceScore).toBe(94);
  });

  it('returns the honeypots and playbooks payloads', async () => {
    const app = createApp();

    const honeypotsResponse = await request(app).get('/honeypots');
    const playbooksResponse = await request(app).get('/playbooks');

    expect(honeypotsResponse.status).toBe(200);
    expect(honeypotsResponse.body.success).toBe(true);
    expect(honeypotsResponse.body.honeypots).toHaveLength(1);
    expect(playbooksResponse.status).toBe(200);
    expect(playbooksResponse.body).toEqual({ playbooks: [] });
  });
});
