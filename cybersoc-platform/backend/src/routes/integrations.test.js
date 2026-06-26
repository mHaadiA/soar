const express = require('express');
const request = require('supertest');

const mockInsertReturning = jest.fn();
const mockThreatInsertReturning = jest.fn();
const mockFirst = jest.fn();
const mockWhere = jest.fn(() => ({
  first: mockFirst,
  orderBy: jest.fn().mockResolvedValue([
    {
      id: 11,
      name: 'Sangfor Syslog',
      type: 'syslog',
      vendor: 'sangfor',
      status: 'connected',
      config: { vendor: 'sangfor', port: 5514, allowed_hosts: ['10.0.0.10'] }
    }
  ]),
  update: jest.fn(() => ({
    returning: jest.fn().mockResolvedValue([
      {
        id: 9,
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514 },
        status: 'connected'
      }
    ])
  })),
  del: jest.fn().mockResolvedValue(1)
}));
const mockDb = jest.fn((table) => {
  if (table === 'integrations') {
    return {
      select: jest.fn().mockReturnThis(),
      orderBy: jest.fn().mockResolvedValue([]),
      where: mockWhere,
      insert: jest.fn(() => ({
        returning: mockInsertReturning
      })),
      update: jest.fn(() => ({
        returning: jest.fn().mockResolvedValue([])
      })),
      del: jest.fn().mockResolvedValue(1)
    };
  }

  if (table === 'threat_events') {
    return {
      insert: jest.fn(() => ({
        returning: mockThreatInsertReturning
      }))
    };
  }

  throw new Error(`Unexpected table: ${table}`);
});
mockDb.raw = jest.fn((value) => value);

const mockTestIntegration = jest.fn();

jest.mock('../config/database', () => mockDb);
jest.mock('../utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn()
}));
jest.mock('../services/IntegrationService', () =>
  jest.fn().mockImplementation(() => ({
    testIntegration: mockTestIntegration
  }))
);

const router = require('./integrations');

function createApp() {
  const app = express();
  app.use(express.json());
  app.use('/integrations', router);
  return app;
}

describe('integrations router', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('creates an integration with parsed object config', async () => {
    mockInsertReturning.mockResolvedValue([
      {
        id: 1,
        name: 'CrowdStrike',
        type: 'edr',
        vendor: 'microsoft',
        config: { endpoint: 'https://api.example.test' },
        status: 'disconnected'
      }
    ]);

    const app = createApp();

    const response = await request(app)
      .post('/integrations')
      .send({
        name: 'CrowdStrike',
        type: 'edr',
        vendor: 'microsoft',
        config: { endpoint: 'https://api.example.test' },
        poll_interval: 120000
      });

    expect(response.status).toBe(201);
    expect(response.body.success).toBe(true);
    expect(mockDb).toHaveBeenCalledWith('integrations');
    expect(mockInsertReturning).toHaveBeenCalledWith('*');
    expect(mockDb.mock.results[0].value.insert).toHaveBeenCalledWith(
      expect.objectContaining({
        name: 'CrowdStrike',
        type: 'edr',
        vendor: 'microsoft',
        config: { endpoint: 'https://api.example.test' },
        status: 'disconnected',
        poll_interval: 120000
      })
    );
  });

  it('rejects invalid JSON config on create', async () => {
    const app = createApp();

    const response = await request(app)
      .post('/integrations')
      .send({
        name: 'Bad Integration',
        type: 'edr',
        vendor: 'microsoft',
        config: '{not-json}'
      });

    expect(response.status).toBe(400);
    expect(response.body.success).toBe(false);
    expect(mockDb).not.toHaveBeenCalledWith('integrations');
  });

  it('parses stored config before testing an integration', async () => {
    mockFirst.mockResolvedValue({
      id: 7,
      name: 'Threat Intel Feed',
      type: 'siem',
      vendor: 'custom',
      config: '{"endpoint":"https://siem.example.test","api_key":"secret"}'
    });
    mockTestIntegration.mockResolvedValue({
      success: true,
      message: 'Connection successful'
    });

    const app = createApp();

    const response = await request(app).post('/integrations/7/test');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      success: true,
      message: 'Connection successful'
    });
    expect(mockTestIntegration).toHaveBeenCalledWith(
      expect.objectContaining({
        config: {
          endpoint: 'https://siem.example.test',
          api_key: 'secret'
        }
      })
    );
  });

  it('creates a syslog integration with connected status', async () => {
    mockInsertReturning.mockResolvedValue([
      {
        id: 9,
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514, allowed_hosts: ['10.0.0.10'] },
        status: 'connected'
      }
    ]);

    const app = createApp();

    const response = await request(app)
      .post('/integrations')
      .send({
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: {
          vendor: 'sangfor',
          port: 5514,
          allowed_hosts: ['10.0.0.10']
        },
        poll_interval: 60000
      });

    expect(response.status).toBe(201);
    expect(response.body.success).toBe(true);
    expect(mockDb.mock.results[0].value.insert).toHaveBeenCalledWith(
      expect.objectContaining({
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        status: 'connected'
      })
    );
  });

  it('normalizes allowed hosts strings into arrays on create', async () => {
    mockInsertReturning.mockResolvedValue([
      {
        id: 10,
        name: 'Sangfor Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514, allowed_hosts: ['10.0.0.10', '10.0.0.11'] },
        status: 'connected'
      }
    ]);

    const app = createApp();

    const response = await request(app)
      .post('/integrations')
      .send({
        name: 'Sangfor Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: {
          vendor: 'sangfor',
          port: 5514,
          allowed_hosts: '10.0.0.10, 10.0.0.11'
        },
        poll_interval: 60000
      });

    expect(response.status).toBe(201);
    expect(mockDb.mock.results[0].value.insert).toHaveBeenCalledWith(
      expect.objectContaining({
        config: expect.objectContaining({
          allowed_hosts: ['10.0.0.10', '10.0.0.11']
        })
      })
    );
  });

  it('updates an integration with parsed config values', async () => {
    mockFirst.mockResolvedValueOnce({
      id: 9,
      name: 'Sangfor EDR Syslog',
      type: 'syslog',
      vendor: 'sangfor',
      status: 'connected',
      config: '{"vendor":"sangfor","port":5514}'
    });
    mockInsertReturning.mockResolvedValue([
      {
        id: 9,
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514 },
        status: 'connected'
      }
    ]);

    const app = createApp();

    const response = await request(app)
      .put('/integrations/9')
      .send({
        name: 'Sangfor EDR Syslog v2',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514 },
        poll_interval: 45000
      });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
  });

  it('normalizes allowed hosts strings on update', async () => {
    mockFirst.mockResolvedValueOnce({
      id: 9,
      name: 'Sangfor EDR Syslog',
      type: 'syslog',
      vendor: 'sangfor',
      status: 'connected',
      config: '{"vendor":"sangfor","port":5514,"allowed_hosts":["10.0.0.10"]}'
    });
    mockInsertReturning.mockResolvedValue([
      {
        id: 9,
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514, allowed_hosts: ['10.0.0.20', '10.0.0.21'] },
        status: 'connected'
      }
    ]);

    const app = createApp();

    const response = await request(app)
      .put('/integrations/9')
      .send({
        name: 'Sangfor EDR Syslog',
        type: 'syslog',
        vendor: 'sangfor',
        config: { vendor: 'sangfor', port: 5514 },
        allowed_hosts: '10.0.0.20\n10.0.0.21',
        poll_interval: 45000
      });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(mockDb.mock.results[0].value.where).toHaveBeenCalledWith('id', '9');
  });

  it('deletes an integration', async () => {
    const app = createApp();

    const response = await request(app).delete('/integrations/9');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
  });

  it('injects a synthetic syslog event for syslog integrations', async () => {
    mockFirst.mockResolvedValue({
      id: 11,
      name: 'Sangfor Syslog',
      type: 'syslog',
      vendor: 'sangfor',
      status: 'connected',
      config: { vendor: 'sangfor', port: 5514, allowed_hosts: ['10.0.0.10'] }
    });
    mockThreatInsertReturning.mockResolvedValue([
      {
        id: 'syslog-1',
        type: 'Sangfor-EDR Syslog',
        severity: 'medium'
      }
    ]);

    const app = createApp();

    const response = await request(app).post('/integrations/11/test-syslog');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(mockDb).toHaveBeenCalledWith('threat_events');
    expect(mockThreatInsertReturning).toHaveBeenCalledWith('*');
  });
});
