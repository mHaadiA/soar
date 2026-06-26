const { csrfProtection } = require('./csrf');
const { AUTH_COOKIE, CSRF_COOKIE } = require('../utils/cookies');

function makeReq({ method = 'POST', path = '/api/incidents', cookies = {}, headers = {} } = {}) {
  return {
    method,
    path,
    cookies,
    get: (name) => headers[name.toLowerCase()]
  };
}

function makeRes() {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  return res;
}

describe('csrfProtection', () => {
  it('allows safe methods without a token', () => {
    const next = jest.fn();
    csrfProtection(makeReq({ method: 'GET' }), makeRes(), next);
    expect(next).toHaveBeenCalledWith();
  });

  it('allows exempt auth endpoints (login)', () => {
    const next = jest.fn();
    csrfProtection(makeReq({ path: '/api/auth/login' }), makeRes(), next);
    expect(next).toHaveBeenCalledWith();
  });

  it('skips Bearer-only requests (no auth cookie)', () => {
    const next = jest.fn();
    csrfProtection(makeReq({ cookies: {} }), makeRes(), next);
    expect(next).toHaveBeenCalledWith();
  });

  it('rejects a cookie-authenticated request with no CSRF header', () => {
    const next = jest.fn();
    const res = makeRes();
    csrfProtection(makeReq({ cookies: { [AUTH_COOKIE]: 'jwt', [CSRF_COOKIE]: 'abc' } }), res, next);
    expect(res.status).toHaveBeenCalledWith(403);
    expect(res.json).toHaveBeenCalledWith({ error: 'Invalid or missing CSRF token' });
    expect(next).not.toHaveBeenCalled();
  });

  it('rejects a mismatched CSRF token', () => {
    const next = jest.fn();
    const res = makeRes();
    csrfProtection(
      makeReq({ cookies: { [AUTH_COOKIE]: 'jwt', [CSRF_COOKIE]: 'abc' }, headers: { 'x-csrf-token': 'different' } }),
      res,
      next
    );
    expect(res.status).toHaveBeenCalledWith(403);
    expect(next).not.toHaveBeenCalled();
  });

  it('allows a matching double-submit token', () => {
    const next = jest.fn();
    const res = makeRes();
    csrfProtection(
      makeReq({ cookies: { [AUTH_COOKIE]: 'jwt', [CSRF_COOKIE]: 'match' }, headers: { 'x-csrf-token': 'match' } }),
      res,
      next
    );
    expect(next).toHaveBeenCalledWith();
    expect(res.status).not.toHaveBeenCalled();
  });
});
