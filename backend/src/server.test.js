const request = require('supertest');

jest.mock('bcryptjs', () => ({
  compare: jest.fn(async () => true),
  hash: jest.fn(async () => '$2a$12$mocked')
}));

const mockUsers = {
  id: 'user-1',
  email: 'test@example.com',
  password_hash: '$2a$12$mocked',
  role: 'admin',
  full_name: 'CyberSOC Admin',
  department: 'Security',
  title: 'Analyst'
};

const usersQuery = {
  whereRaw: jest.fn(() => usersQuery),
  where: jest.fn(() => usersQuery),
  first: jest.fn(async () => mockUsers),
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

const mockRedis = {
  isConnected: jest.fn(() => true),
  close: jest.fn()
};

jest.mock('./config/database', () => mockDatabase);
jest.mock('./config/redis', () => mockRedis);
jest.mock('./services/ThreatDetectionService', () =>
  jest.fn().mockImplementation(() => ({
    start: jest.fn(),
    stop: jest.fn()
  }))
);
jest.mock('./services/IntegrationService', () =>
  jest.fn().mockImplementation(() => ({
    start: jest.fn(),
    stop: jest.fn()
  }))
);
jest.mock('./services/PlaybookService', () =>
  jest.fn().mockImplementation(() => ({
    start: jest.fn(),
    stop: jest.fn()
  }))
);
jest.mock('./services/RealTimeService', () =>
  jest.fn().mockImplementation(() => ({
    start: jest.fn(),
    stop: jest.fn()
  }))
);
jest.mock('./utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn()
}));

const { app } = require('./server');

describe('backend app', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    process.env.npm_package_version = '1.0.0-test';
    process.env.JWT_SECRET = 'test-secret';
    mockDatabase.checkConnection.mockResolvedValue(true);
    mockRedis.isConnected.mockReturnValue(true);
  });

  it('returns health information', async () => {
    const response = await request(app).get('/health');

    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      status: 'healthy',
      version: '1.0.0-test',
      services: {
        database: true,
        redis: true,
        auth: expect.any(Boolean)
      }
    });
    expect(typeof response.body.timestamp).toBe('string');
  });

  it('returns degraded health with a failing status code when dependencies are down', async () => {
    mockRedis.isConnected.mockReturnValue(false);

    const response = await request(app).get('/health');

    expect(response.status).toBe(503);
    expect(response.body).toMatchObject({
      status: 'degraded',
      services: {
        database: true,
        redis: false,
        auth: true
      }
    });
  });

  it('keeps auth routes mounted', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'test@example.com',
      password: 'secret'
    });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.token).toEqual(expect.any(String));
    expect(response.body.user.email).toBe('test@example.com');
  });

  it('blocks public registration', async () => {
    const response = await request(app).post('/api/auth/register').send({
      email: 'new@example.com',
      password: 'secret',
      role: 'admin'
    });

    expect(response.status).toBe(403);
    expect(response.body.success).toBe(false);
  });

  it('exposes Prometheus metrics at /metrics', async () => {
    const response = await request(app).get('/metrics');

    expect(response.status).toBe(200);
    expect(response.headers['content-type']).toMatch(/text\/plain/);
    expect(response.text).toContain('http_request_duration_seconds');
  });

  it('returns 404 for unknown routes', async () => {
    const response = await request(app).get('/no-such-route');

    expect(response.status).toBe(404);
    expect(response.body).toEqual({
      error: 'Route not found'
    });
  });
});
