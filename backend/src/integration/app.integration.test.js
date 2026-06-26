const request = require('supertest');
const { app } = require('../server');
const db = require('../config/database');
const redis = require('../config/redis');

jest.setTimeout(30000);

const ADMIN_EMAIL = 'admin@cybersoc.local';
const ANALYST_EMAIL = 'analyst@cybersoc.local';
const PASSWORD = process.env.INITIAL_ADMIN_PASSWORD;

// Tolerant envelope unwrap — routes return data under data/<resource>/root.
function payload(body, key) {
  if (body == null) return body;
  if (body.data !== undefined) return body.data;
  if (key && body[key] !== undefined) return body[key];
  return body;
}

async function login(email) {
  const agent = request.agent(app);
  const res = await agent.post('/api/auth/login').send({ email, password: PASSWORD });
  return { agent, res, csrf: res.body && res.body.csrfToken };
}

// Perform a state-changing request with a CSRF token that matches the CURRENT
// cookie. GET /api/auth/me re-issues the csrf cookie and returns the matching
// token, so fetching it immediately before the write keeps header == cookie
// (the cookie can rotate across requests).
async function authedWrite(agent, method, url, body) {
  const csrf = (await agent.get('/api/auth/me')).body.csrfToken;
  let req = agent[method](url).set('X-CSRF-Token', csrf);
  if (body !== undefined) {
    req = req.send(body);
  }
  return req;
}

let admin;
let analyst;

beforeAll(async () => {
  admin = await login(ADMIN_EMAIL);
  analyst = await login(ANALYST_EMAIL);
});

afterAll(async () => {
  await db.close().catch(() => {});
  await redis.close().catch(() => {});
});

describe('auth (real bcrypt + JWT + cookie)', () => {
  it('logs in the seeded admin and sets an HttpOnly cookie', () => {
    expect(admin.res.status).toBe(200);
    expect(admin.res.body.success).toBe(true);
    expect(admin.res.body.user.email).toBe(ADMIN_EMAIL);
    expect(admin.res.body.token).toEqual(expect.any(String));
    const cookies = (admin.res.headers['set-cookie'] || []).join(';');
    expect(cookies).toMatch(/cybersoc_token=/);
    expect(cookies).toMatch(/HttpOnly/i);
  });

  it('restores the session from the cookie via /api/auth/me', async () => {
    const me = await admin.agent.get('/api/auth/me');
    expect(me.status).toBe(200);
    expect(me.body.user.email).toBe(ADMIN_EMAIL);
  });

  it('rejects invalid credentials', async () => {
    const res = await request(app).post('/api/auth/login').send({ email: ADMIN_EMAIL, password: 'wrong-password' });
    expect(res.status).toBe(401);
  });
});

describe('RBAC matrix (real roles)', () => {
  it('allows admin to list users but forbids analyst (admin-only)', async () => {
    const asAdmin = await admin.agent.get('/api/users');
    const asAnalyst = await analyst.agent.get('/api/users');
    expect(asAdmin.status).toBe(200);
    expect(asAnalyst.status).toBe(403);
  });

  it('allows any authenticated role to read incidents', async () => {
    const res = await analyst.agent.get('/api/incidents');
    expect(res.status).toBe(200);
  });

  it('forbids analyst from creating a user (admin-only write)', async () => {
    const res = await authedWrite(analyst.agent, 'post', '/api/users', { email: 'nope@x.io', password: 'Secret123!' });
    expect(res.status).toBe(403);
  });

  it('blocks a cookie-authenticated state change without a CSRF token', async () => {
    const res = await admin.agent.post('/api/incidents').send({ title: 'no csrf', description: 'd' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/CSRF/i);
  });
});

describe('incident lifecycle: create -> update -> note -> status history', () => {
  let incidentId;

  it('creates an incident', async () => {
    const res = await authedWrite(admin.agent, 'post', '/api/incidents', {
      title: 'INT incident', description: 'created by integration test', severity: 'high'
    });
    expect([200, 201]).toContain(res.status);
    const incident = payload(res.body, 'incident');
    incidentId = incident.id;
    expect(incidentId).toBeTruthy();
  });

  it('an analyst (operator) can also create an incident', async () => {
    const res = await authedWrite(analyst.agent, 'post', '/api/incidents', {
      title: 'analyst incident', description: 'operator write', severity: 'low'
    });
    expect([200, 201]).toContain(res.status);
  });

  it('updates the incident', async () => {
    const res = await authedWrite(admin.agent, 'patch', `/api/incidents/${incidentId}`, { title: 'INT incident (updated)' });
    expect(res.status).toBe(200);
  });

  it('adds a note', async () => {
    const res = await authedWrite(admin.agent, 'post', `/api/incidents/${incidentId}/notes`, { body: 'first analyst note' });
    expect([200, 201]).toContain(res.status);
  });

  it('transitions status and records history', async () => {
    const res = await authedWrite(admin.agent, 'patch', `/api/incidents/${incidentId}/status`, { status: 'investigating' });
    expect(res.status).toBe(200);
  });

  it('GET reflects the full lifecycle (status + note + history)', async () => {
    const res = await admin.agent.get(`/api/incidents/${incidentId}`);
    expect(res.status).toBe(200);
    const incident = payload(res.body, 'incident');
    expect(incident.status).toBe('investigating');
    const notes = incident.notes || [];
    const history = incident.status_history || incident.statusHistory || [];
    expect(notes.length).toBeGreaterThanOrEqual(1);
    expect(history.length).toBeGreaterThanOrEqual(1);
  });
});

describe('assets: create + list + subnet scan record', () => {
  let assetId;

  it('creates an asset', async () => {
    const res = await authedWrite(admin.agent, 'post', '/api/assets', { name: 'INT-asset', ip: '10.99.99.9' });
    expect([200, 201]).toContain(res.status);
    const asset = payload(res.body, 'asset');
    assetId = asset.id;
    expect(assetId).toBeTruthy();
  });

  it('lists the created asset', async () => {
    const res = await admin.agent.get('/api/assets');
    expect(res.status).toBe(200);
    const rows = payload(res.body, 'assets') || [];
    expect(Array.isArray(rows)).toBe(true);
    expect(rows.some((a) => a.id === assetId)).toBe(true);
  });

  it('records a subnet scan (localhost, no external network)', async () => {
    const res = await authedWrite(admin.agent, 'post', '/api/assets/scan', {
      subnet: '127.0.0.1/32', ports: [22], mode: 'tcp', createAssets: false
    });
    expect([200, 400]).toContain(res.status);
    expect(typeof res.body.success).toBe('boolean');
    if (res.status === 200) {
      expect(Array.isArray(res.body.results)).toBe(true);
    }
  });
});

describe('integration: create -> test -> delete (+ RBAC)', () => {
  let integrationId;

  it('creates a syslog integration (admin)', async () => {
    const res = await authedWrite(admin.agent, 'post', '/api/integrations', {
      name: 'INT syslog', type: 'syslog', vendor: 'custom', config: { port: 5599 }
    });
    expect([200, 201]).toContain(res.status);
    const integration = payload(res.body, 'integration');
    integrationId = integration.id;
    expect(integrationId).toBeTruthy();
  });

  it('tests the integration without any external network call', async () => {
    const res = await authedWrite(admin.agent, 'post', `/api/integrations/${integrationId}/test`, {});
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
  });

  it('forbids analyst from deleting an integration (admin-only)', async () => {
    const res = await authedWrite(analyst.agent, 'delete', `/api/integrations/${integrationId}`);
    expect(res.status).toBe(403);
  });

  it('admin deletes the integration', async () => {
    const res = await authedWrite(admin.agent, 'delete', `/api/integrations/${integrationId}`);
    expect([200, 204]).toContain(res.status);
  });
});

describe('observability endpoints', () => {
  it('/health reports real database connectivity', async () => {
    const res = await request(app).get('/health');
    expect([200, 503]).toContain(res.status);
    expect(res.body.services.database).toBe(true);
  });

  it('/metrics exposes Prometheus data', async () => {
    const res = await request(app).get('/metrics');
    expect(res.status).toBe(200);
    expect(res.text).toContain('http_request_duration_seconds');
  });
});
