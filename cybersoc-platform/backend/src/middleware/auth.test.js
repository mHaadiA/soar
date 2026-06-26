const jwt = require('jsonwebtoken');

const mockLogger = {
  warn: jest.fn(),
  error: jest.fn()
};

jest.mock('jsonwebtoken');
jest.mock('../utils/logger', () => mockLogger);

process.env.JWT_SECRET = 'test-secret';

const { authenticate, authorize } = require('./auth');

function createResponse() {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  return res;
}

describe('auth middleware', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('rejects missing bearer tokens', async () => {
    const req = { headers: {} };
    const res = createResponse();
    const next = jest.fn();

    await authenticate(req, res, next);

    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'No token provided' });
    expect(next).not.toHaveBeenCalled();
  });

  it('rejects invalid bearer tokens', async () => {
    const req = { headers: { authorization: 'Bearer bad-token' } };
    const res = createResponse();
    const next = jest.fn();

    jwt.verify.mockImplementation(() => {
      throw new Error('invalid token');
    });

    await authenticate(req, res, next);

    expect(jwt.verify).toHaveBeenCalledWith('bad-token', 'test-secret');
    expect(mockLogger.warn).toHaveBeenCalled();
    expect(res.status).toHaveBeenCalledWith(401);
    expect(res.json).toHaveBeenCalledWith({ error: 'Invalid token' });
    expect(next).not.toHaveBeenCalled();
  });

  it('attaches the decoded user for valid bearer tokens', async () => {
    const req = { headers: { authorization: 'Bearer good-token' } };
    const res = createResponse();
    const next = jest.fn();

    jwt.verify.mockReturnValue({ id: 'user-1', role: 'admin' });

    await authenticate(req, res, next);

    expect(jwt.verify).toHaveBeenCalledWith('good-token', 'test-secret');
    expect(req.user).toEqual({ id: 'user-1', role: 'admin' });
    expect(next).toHaveBeenCalledWith();
  });

  it('enforces role-based authorization', () => {
    const res = createResponse();
    const next = jest.fn();

    authorize(['admin'])({ user: { role: 'analyst' } }, res, next);

    expect(res.status).toHaveBeenCalledWith(403);
    expect(res.json).toHaveBeenCalledWith({
      error: 'Forbidden: Insufficient permissions'
    });
    expect(next).not.toHaveBeenCalled();
  });

  it('allows authorized roles through', () => {
    const res = createResponse();
    const next = jest.fn();

    authorize(['admin'])({ user: { role: 'admin' } }, res, next);

    expect(next).toHaveBeenCalledWith();
    expect(res.status).not.toHaveBeenCalled();
  });
});
