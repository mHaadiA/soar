const crypto = require('crypto');

// Cookie names. The auth cookie is HttpOnly (never readable by JS); the CSRF
// cookie is deliberately readable so the SPA can echo it in a request header
// (double-submit-cookie pattern).
const AUTH_COOKIE = 'cybersoc_token';
const CSRF_COOKIE = 'csrf_token';

// Matches the JWT's 8h expiry so the cookie and token age out together.
const MAX_AGE_MS = 8 * 60 * 60 * 1000;

// Secure flag: explicit COOKIE_SECURE wins, else on in production. Disable only
// for local http development.
function isSecure() {
  if (process.env.COOKIE_SECURE !== undefined && process.env.COOKIE_SECURE !== '') {
    return String(process.env.COOKIE_SECURE).toLowerCase() === 'true';
  }
  return process.env.NODE_ENV === 'production';
}

function authCookieOptions() {
  return {
    httpOnly: true,
    secure: isSecure(),
    sameSite: 'strict',
    maxAge: MAX_AGE_MS,
    path: '/'
  };
}

function csrfCookieOptions() {
  return {
    httpOnly: false, // must be readable by the SPA to echo in the X-CSRF-Token header
    secure: isSecure(),
    sameSite: 'strict',
    maxAge: MAX_AGE_MS,
    path: '/'
  };
}

function generateCsrfToken() {
  return crypto.randomBytes(32).toString('hex');
}

// Minimal cookie-header parser — avoids pulling in cookie-parser as a dependency.
function parseCookieHeader(header) {
  const out = {};
  if (!header) {
    return out;
  }

  for (const part of header.split(';')) {
    const index = part.indexOf('=');
    if (index === -1) {
      continue;
    }
    const name = part.slice(0, index).trim();
    if (!name) {
      continue;
    }
    const value = part.slice(index + 1).trim();
    try {
      out[name] = decodeURIComponent(value);
    } catch {
      out[name] = value;
    }
  }

  return out;
}

// Express middleware: populate req.cookies from the Cookie header.
function parseCookies(req, _res, next) {
  req.cookies = parseCookieHeader(req.headers && req.headers.cookie);
  next();
}

// Set the auth cookie plus a fresh CSRF token. Returns the CSRF token so callers
// can also surface it in the response body.
function setAuthCookies(res, token) {
  const csrfToken = generateCsrfToken();
  res.cookie(AUTH_COOKIE, token, authCookieOptions());
  res.cookie(CSRF_COOKIE, csrfToken, csrfCookieOptions());
  return csrfToken;
}

function clearAuthCookies(res) {
  const base = { path: '/', sameSite: 'strict', secure: isSecure() };
  res.clearCookie(AUTH_COOKIE, { ...base, httpOnly: true });
  res.clearCookie(CSRF_COOKIE, { ...base, httpOnly: false });
}

module.exports = {
  AUTH_COOKIE,
  CSRF_COOKIE,
  MAX_AGE_MS,
  isSecure,
  authCookieOptions,
  csrfCookieOptions,
  generateCsrfToken,
  parseCookieHeader,
  parseCookies,
  setAuthCookies,
  clearAuthCookies
};
