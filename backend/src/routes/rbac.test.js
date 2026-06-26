const request = require('supertest');
const jwt = require('jsonwebtoken');

process.env.JWT_SECRET = 'test-secret';

// A permissive, chainable+thenable query stub so guarded handlers that pass RBAC
// reach the DB layer without crashing (RBAC assertions only care about 401/403).
function makeQuery() {
  const proxy = new Proxy(function () {}, {
    get(_target, prop) {
      if (prop === 'then') {
        return (resolve) => resolve([]);
      }
      return () => proxy;
    }
  });
  return proxy;
}

const mockDatabase = Object.assign(
  jest.fn(() => makeQuery()),
  {
    raw: jest.fn(async () => []),
    isConnected: jest.fn(() => true),
    checkConnection: jest.fn(async () => true),
    close: jest.fn()
  }
);

jest.mock('../config/database', () => mockDatabase);
jest.mock('../config/redis', () => ({ isConnected: jest.fn(() => true), close: jest.fn() }));
jest.mock('../utils/logger', () => ({ info: jest.fn(), warn: jest.fn(), error: jest.fn() }));
jest.mock('../services/ThreatDetectionService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));
jest.mock('../services/IntegrationService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));
jest.mock('../services/PlaybookService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));
jest.mock('../services/RealTimeService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));
jest.mock('../services/SyslogService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));
jest.mock('../services/VulnerabilityBaselineService', () => jest.fn().mockImplementation(() => ({ start: jest.fn(), stop: jest.fn() })));

const { app } = require('../server');

// Bearer auth keeps these requests CSRF-exempt, isolating RBAC behaviour.
function bearer(role) {
  const token = jwt.sign({ id: `u-${role}`, email: `${role}@x.io`, role, name: role }, 'test-secret');
  return `Bearer ${token}`;
}

function authed(method, path, role) {
  return request(app)[method](path).set('Authorization', bearer(role));
}

describe('RBAC enforcement', () => {
  describe('authentication gate', () => {
    it('returns 401 without a token', async () => {
      const res = await request(app).get('/api/alerts');
      expect(res.status).toBe(401);
    });
  });

  describe('reads are open to any authenticated role', () => {
    it('allows an auditor to read alerts', async () => {
      const res = await authed('get', '/api/alerts', 'auditor');
      expect(res.status).not.toBe(401);
      expect(res.status).not.toBe(403);
    });

    it('allows an analyst to read incidents', async () => {
      const res = await authed('get', '/api/incidents', 'analyst');
      expect(res.status).not.toBe(403);
    });
  });

  describe('operator writes', () => {
    it('forbids an auditor from creating an incident (read-only role)', async () => {
      const res = await authed('post', '/api/incidents', 'auditor').send({ title: 't', description: 'd' });
      expect(res.status).toBe(403);
    });

    it('allows an analyst to create an incident', async () => {
      const res = await authed('post', '/api/incidents', 'analyst').send({ title: 't', description: 'd' });
      expect(res.status).not.toBe(401);
      expect(res.status).not.toBe(403);
    });

    it('allows an analyst to create an asset', async () => {
      const res = await authed('post', '/api/assets', 'analyst').send({ name: 'a', ip: '10.0.0.1' });
      expect(res.status).not.toBe(403);
    });
  });

  describe('admin-only: user management', () => {
    it('forbids an analyst from listing users', async () => {
      const res = await authed('get', '/api/users', 'analyst');
      expect(res.status).toBe(403);
    });

    it('forbids an analyst from creating a user', async () => {
      const res = await authed('post', '/api/users', 'analyst').send({ email: 'x@y.io', password: 'p' });
      expect(res.status).toBe(403);
    });

    it('allows an admin to list users', async () => {
      const res = await authed('get', '/api/users', 'admin');
      expect(res.status).not.toBe(401);
      expect(res.status).not.toBe(403);
    });

    it('forbids an analyst from reading roles', async () => {
      const res = await authed('get', '/api/roles', 'analyst');
      expect(res.status).toBe(403);
    });
  });

  describe('admin-only: licensing', () => {
    it('lets any role read the license', async () => {
      const res = await authed('get', '/api/licensing', 'analyst');
      expect(res.status).not.toBe(403);
    });

    it('forbids a non-admin from creating a license', async () => {
      const res = await authed('post', '/api/licensing', 'analyst').send({ key: 'x' });
      expect(res.status).toBe(403);
    });

    it('allows an admin to create a license', async () => {
      const res = await authed('post', '/api/licensing', 'admin').send({ key: 'x' });
      expect(res.status).not.toBe(403);
    });
  });

  describe('integrations: admin manages connectors, operators run actions', () => {
    it('forbids an analyst from creating an integration', async () => {
      const res = await authed('post', '/api/integrations', 'analyst').send({ name: 'n', type: 'siem', vendor: 'custom' });
      expect(res.status).toBe(403);
    });

    it('allows an admin to create an integration', async () => {
      const res = await authed('post', '/api/integrations', 'admin').send({ name: 'n', type: 'siem', vendor: 'custom' });
      expect(res.status).not.toBe(403);
    });

    it('forbids an analyst from deleting an integration', async () => {
      const res = await authed('delete', '/api/integrations/abc', 'analyst');
      expect(res.status).toBe(403);
    });

    it('allows an admin to delete an integration', async () => {
      const res = await authed('delete', '/api/integrations/abc', 'admin');
      expect(res.status).not.toBe(403);
    });

    it('allows an analyst (operator) to trigger a connector sync action', async () => {
      const res = await authed('post', '/api/integrations/abc/sync', 'analyst');
      expect(res.status).not.toBe(401);
      expect(res.status).not.toBe(403);
    });

    it('forbids an auditor from triggering a connector sync action', async () => {
      const res = await authed('post', '/api/integrations/abc/sync', 'auditor');
      expect(res.status).toBe(403);
    });
  });
});
