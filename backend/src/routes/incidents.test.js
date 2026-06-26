const express = require('express');
const request = require('supertest');

const mockInsertReturning = jest.fn();
const mockSelect = jest.fn().mockReturnThis();
const mockOrderBy = jest.fn();
const mockFirst = jest.fn().mockResolvedValue({
  id: 'incident-1',
  incident_number: 'INC-2026-000001',
  title: 'Synthetic Incident',
  description: 'Persisted from alert workflow',
  severity: 'high',
  status: 'open',
  source_type: 'correlated_alert',
  source_id: 'alert-1',
  context: {},
  tags: ['syslog'],
  notes: []
});
const mockUpdateReturning = jest.fn().mockResolvedValue([
  {
    id: 'incident-1',
    incident_number: 'INC-2026-000001',
    title: 'Synthetic Incident',
    description: 'Persisted from alert workflow',
    severity: 'high',
    status: 'investigating',
    source_type: 'correlated_alert',
    source_id: 'alert-1',
    context: {},
    tags: ['syslog'],
    notes: [{ id: 'note-1', body: 'Investigating', author: 'SOC', created_at: new Date().toISOString() }]
  }
]);
const mockWhere = jest.fn(() => ({
  first: mockFirst,
  update: jest.fn(() => ({
    returning: mockUpdateReturning
  }))
}));

const mockDb = jest.fn((table) => {
  if (table !== 'incidents') {
    throw new Error(`Unexpected table: ${table}`);
  }

  return {
    select: mockSelect,
    orderBy: mockOrderBy.mockResolvedValue([
      {
        id: 'incident-1',
        incident_number: 'INC-2026-000001',
        title: 'Synthetic Incident',
        description: 'Persisted from alert workflow',
        severity: 'high',
        status: 'open',
        source_type: 'correlated_alert',
        source_id: 'alert-1',
        context: {},
        tags: ['syslog']
      }
    ]),
    where: mockWhere,
    insert: jest.fn(() => ({
      returning: mockInsertReturning
    }))
  };
});

jest.mock('../config/database', () => mockDb);
jest.mock('../utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn()
}));

const router = require('./incidents');

function createApp() {
  const app = express();
  app.use(express.json());
  app.use('/incidents', router);
  return app;
}

describe('incidents router', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('lists incidents', async () => {
    const app = createApp();
    const response = await request(app).get('/incidents');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(mockDb).toHaveBeenCalledWith('incidents');
    expect(mockSelect).toHaveBeenCalled();
    expect(mockOrderBy).toHaveBeenCalledWith('created_at', 'desc');
  });

  it('creates a persisted incident', async () => {
    mockInsertReturning.mockResolvedValue([
      {
        id: 'incident-1',
        incident_number: 'INC-2026-000001',
        title: 'Synthetic Incident',
        description: 'Persisted from alert workflow',
        severity: 'high',
        status: 'open',
        source_type: 'correlated_alert',
        source_id: 'alert-1',
        context: { alert_id: 'alert-1' },
        tags: ['syslog']
      }
    ]);

    const app = createApp();
    const response = await request(app).post('/incidents').send({
      title: 'Synthetic Incident',
      description: 'Persisted from alert workflow',
      severity: 'high',
      source_type: 'correlated_alert',
      source_id: 'alert-1',
      tags: ['syslog'],
      context: { alert_id: 'alert-1' }
    });

    expect(response.status).toBe(201);
    expect(response.body.success).toBe(true);
    expect(mockDb).toHaveBeenCalledWith('incidents');
    expect(mockInsertReturning).toHaveBeenCalledWith('*');
    // jsonb columns are serialized to JSON strings before insert (node-postgres
    // would otherwise encode raw arrays as invalid Postgres array literals).
    expect(mockDb.mock.results[0].value.insert).toHaveBeenCalledWith(
      expect.objectContaining({
        title: 'Synthetic Incident',
        description: 'Persisted from alert workflow',
        severity: 'high',
        source_type: 'correlated_alert',
        source_id: 'alert-1',
        tags: JSON.stringify(['syslog']),
        context: JSON.stringify({ alert_id: 'alert-1' })
      })
    );
  });

  it('updates incident status', async () => {
    const app = createApp();
    const response = await request(app).patch('/incidents/incident-1/status').send({ status: 'resolved' });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(mockDb.mock.results[0].value.where).toHaveBeenCalledWith('id', 'incident-1');
  });

  it('updates incident details', async () => {
    const app = createApp();
    const response = await request(app).patch('/incidents/incident-1').send({
      title: 'Updated title',
      description: 'Updated description',
      assigned_to: 'Analyst One',
      resolution_summary: 'Contained and closed',
      tags: 'syslog, sangfor',
      due_at: '2026-05-08T12:00:00.000Z'
    });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(mockDb.mock.results[0].value.where).toHaveBeenCalledWith('id', 'incident-1');
  });

  it('adds an incident note', async () => {
    mockUpdateReturning.mockResolvedValue([
      {
        id: 'incident-1',
        incident_number: 'INC-2026-000001',
        title: 'Synthetic Incident',
        description: 'Persisted from alert workflow',
        severity: 'high',
        status: 'open',
        source_type: 'correlated_alert',
        source_id: 'alert-1',
        context: {},
        tags: ['syslog'],
        notes: [{ id: 'note-1', body: 'Need containment', author: 'SOC', created_at: new Date().toISOString() }]
      }
    ]);

    const app = createApp();
    const response = await request(app).post('/incidents/incident-1/notes').send({
      body: 'Need containment',
      author: 'SOC'
    });

    expect(response.status).toBe(201);
    expect(response.body.success).toBe(true);
    expect(mockDb.mock.results[0].value.where).toHaveBeenCalledWith('id', 'incident-1');
  });
});
