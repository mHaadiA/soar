const express = require('express');
const request = require('supertest');

jest.mock('../config/database', () => {
  const db = jest.fn((table) => {
    if (table === 'correlated_alerts') {
      return {
        select: jest.fn().mockReturnThis(),
        orderBy: jest.fn().mockResolvedValue([
          {
            id: 'corr-1',
            type: 'Brute Force Attack',
            severity: 'high',
            source: '10.0.0.10',
            description: 'Detected repeated login attempts',
            events: ['evt-1', 'evt-2'],
            confidence: 0.92,
            status: 'active',
            created_at: new Date().toISOString(),
            updated_at: new Date().toISOString()
          }
        ])
      };
    }

    throw new Error(`Unexpected table: ${table}`);
  });

  return db;
});

jest.mock('../services/dataStore', () => ({
  listRows: jest.fn(async (table) => {
    if (table !== 'alerts') {
      throw new Error(`Unexpected table: ${table}`);
    }

    return {
      rows: [
        {
          id: 'alert-1',
          title: 'Syslog Alert',
          severity: 'high',
          status: 'active',
          source: 'sangfor',
          created_at: new Date().toISOString(),
          description: 'Raw syslog alert'
        }
      ],
      source: 'test'
    };
  })
}));

const router = require('./alerts');

function createApp() {
  const app = express();
  app.use('/alerts', router);
  return app;
}

describe('alerts router', () => {
  it('returns raw alerts', async () => {
    const response = await request(createApp()).get('/alerts');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.alerts).toHaveLength(1);
  });

  it('returns correlated alerts', async () => {
    const response = await request(createApp()).get('/alerts/correlated');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.alerts).toHaveLength(1);
    expect(response.body.alerts[0].type).toBe('Brute Force Attack');
  });
});
