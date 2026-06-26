const request = require('supertest');

process.env.JWT_SECRET = 'test-secret';

jest.mock('bcryptjs', () => ({
  compare: jest.fn(async () => true),
  hash: jest.fn(async () => '$2a$12$mocked')
}));

const mockUser = {
  id: 'user-1',
  email: 'analyst@example.com',
  password_hash: '$2a$12$mocked',
  role: 'admin',
  full_name: 'CyberSOC Admin',
  department: 'Security',
  title: 'Analyst'
};

const usersQuery = {
  whereRaw: jest.fn(() => usersQuery),
  where: jest.fn(() => usersQuery),
  first: jest.fn(async () => mockUser),
  update: jest.fn(async () => 1)
};

const mockDatabase = Object.assign(
  jest.fn(() => usersQuery),
  {
    raw: jest.fn(async () => [{ '?column?': 1 }]),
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

function cookieHeader(res) {
  return res.headers['set-cookie'] || [];
}

function findCookie(setCookies, name) {
  return setCookies.find((entry) => entry.startsWith(`${name}=`));
}

describe('cookie-based auth flow', () => {
  it('sets an HttpOnly JWT cookie and a readable CSRF cookie on login', async () => {
    const res = await request(app)
      .post('/api/auth/login')
      .send({ email: 'analyst@example.com', password: 'secret' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.token).toEqual(expect.any(String));
    expect(res.body.csrfToken).toEqual(expect.any(String));

    const cookies = cookieHeader(res);
    const authCookie = findCookie(cookies, 'cybersoc_token');
    const csrfCookie = findCookie(cookies, 'csrf_token');

    expect(authCookie).toBeDefined();
    expect(authCookie).toMatch(/HttpOnly/i);
    expect(csrfCookie).toBeDefined();
    expect(csrfCookie).not.toMatch(/HttpOnly/i); // SPA must be able to read it
  });

  it('restores the session from the cookie via GET /api/auth/me', async () => {
    const agent = request.agent(app);
    await agent.post('/api/auth/login').send({ email: 'analyst@example.com', password: 'secret' });

    const me = await agent.get('/api/auth/me');
    expect(me.status).toBe(200);
    expect(me.body.user.email).toBe('analyst@example.com');
  });

  it('rejects GET /api/auth/me without a session cookie', async () => {
    const res = await request(app).get('/api/auth/me');
    expect(res.status).toBe(401);
  });

  it('clears the cookies on logout', async () => {
    const res = await request(app).post('/api/auth/logout');
    expect(res.status).toBe(200);
    const cookies = cookieHeader(res);
    expect(findCookie(cookies, 'cybersoc_token')).toMatch(/Expires=Thu, 01 Jan 1970/i);
    expect(findCookie(cookies, 'csrf_token')).toMatch(/Expires=Thu, 01 Jan 1970/i);
  });

  it('blocks a cookie-authenticated state change without a CSRF token', async () => {
    const agent = request.agent(app);
    await agent.post('/api/auth/login').send({ email: 'analyst@example.com', password: 'secret' });

    const res = await agent.post('/api/incidents').send({ title: 'x', description: 'y' });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/CSRF/i);
  });

  it('allows a cookie-authenticated state change with a matching CSRF token', async () => {
    const agent = request.agent(app);
    const login = await agent.post('/api/auth/login').send({ email: 'analyst@example.com', password: 'secret' });
    const csrfToken = login.body.csrfToken;

    const res = await agent
      .post('/api/incidents')
      .set('X-CSRF-Token', csrfToken)
      .send({ title: 'x', description: 'y' });

    // CSRF + auth both pass; the request reaches the handler (may 500 on the mock db).
    expect(res.status).not.toBe(403);
    expect(res.status).not.toBe(401);
  });

  it('exchanges a legacy Bearer token for a cookie session', async () => {
    const jwt = require('jsonwebtoken');
    const legacyToken = jwt.sign(
      { id: 'user-1', email: 'analyst@example.com', role: 'admin', name: 'CyberSOC Admin' },
      'test-secret',
      { expiresIn: '8h' }
    );

    const res = await request(app)
      .post('/api/auth/exchange')
      .set('Authorization', `Bearer ${legacyToken}`);

    expect(res.status).toBe(200);
    expect(res.body.user.email).toBe('analyst@example.com');
    expect(findCookie(cookieHeader(res), 'cybersoc_token')).toMatch(/HttpOnly/i);
  });
});
