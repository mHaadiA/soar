const crypto = require('crypto');
const { AUTH_COOKIE, CSRF_COOKIE } = require('../utils/cookies');

const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

// State-changing endpoints reached before a CSRF token can exist. Login/exchange
// establish the session (and issue the CSRF cookie); register is always rejected.
const EXEMPT_PATHS = new Set([
  '/api/auth/login',
  '/api/auth/exchange',
  '/api/auth/register'
]);

function timingSafeEqual(a, b) {
  const bufferA = Buffer.from(String(a));
  const bufferB = Buffer.from(String(b));
  if (bufferA.length !== bufferB.length) {
    return false;
  }
  return crypto.timingSafeEqual(bufferA, bufferB);
}

// Double-submit-cookie CSRF protection. Only enforced for cookie-authenticated,
// state-changing requests — Bearer-token (API) clients can't be CSRF'd because an
// attacker cannot set the Authorization header cross-site, so they are skipped.
function csrfProtection(req, res, next) {
  if (SAFE_METHODS.has(req.method)) {
    return next();
  }

  if (EXEMPT_PATHS.has(req.path)) {
    return next();
  }

  const cookieAuthToken = req.cookies && req.cookies[AUTH_COOKIE];
  if (!cookieAuthToken) {
    // No cookie session → not a browser ambient-credential request.
    return next();
  }

  const headerToken = req.get('X-CSRF-Token') || req.get('X-XSRF-Token');
  const cookieToken = req.cookies && req.cookies[CSRF_COOKIE];

  if (!headerToken || !cookieToken || !timingSafeEqual(headerToken, cookieToken)) {
    return res.status(403).json({ error: 'Invalid or missing CSRF token' });
  }

  return next();
}

module.exports = { csrfProtection, EXEMPT_PATHS };
