const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../config/database');
const logger = require('../utils/logger');
const { authenticate } = require('../middleware/auth');
const {
  setAuthCookies,
  clearAuthCookies,
  generateCsrfToken,
  csrfCookieOptions,
  CSRF_COOKIE
} = require('../utils/cookies');

const router = express.Router();

function getJwtSecret() {
  if (!process.env.JWT_SECRET) {
    throw new Error('JWT_SECRET is required');
  }

  return process.env.JWT_SECRET;
}

function signToken(user) {
  return jwt.sign(user, getJwtSecret(), {
    expiresIn: '8h'
  });
}

// Shape the public user object returned to clients (no password hash, etc.).
function publicUser(source) {
  return {
    id: source.id,
    email: source.email,
    role: source.role,
    name: source.name || source.full_name || source.email,
    department: source.department,
    title: source.title
  };
}

router.post('/login', async (req, res) => {
  const email = req.body?.email;
  const password = req.body?.password;

  if (!email || !password) {
    return res.status(400).json({ success: false, error: 'Email and password are required' });
  }

  try {
    const userRow = await db('users').whereRaw('lower(email) = lower(?)', [email]).first();

    if (!userRow) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }

    const validPassword = await bcrypt.compare(password, userRow.password_hash);
    if (!validPassword) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }

    const user = {
      id: userRow.id,
      email: userRow.email,
      role: userRow.role,
      name: userRow.full_name || userRow.email,
      department: userRow.department,
      title: userRow.title
    };

    await db('users')
      .where('id', userRow.id)
      .update({ last_login: new Date(), updated_at: new Date() });

    const token = signToken(user);
    // Deliver the JWT in an HttpOnly cookie (primary) and issue a CSRF token.
    // The token is also returned in the body during the Bearer transition window.
    const csrfToken = setAuthCookies(res, token);

    return res.json({ success: true, token, csrfToken, user });
  } catch (error) {
    logger.error('Failed to authenticate user:', error);
    return res.status(503).json({ success: false, error: 'Authentication service unavailable' });
  }
});

router.post('/register', async (req, res) => {
  return res.status(403).json({
    success: false,
    error: 'Public registration is disabled. Create users from User Management.'
  });
});

router.post('/logout', async (req, res) => {
  clearAuthCookies(res);
  res.json({ success: true });
});

// Current session — used by the SPA to restore auth on load from the cookie.
// Re-issues the CSRF cookie so a reloaded client always has a current token.
router.get('/me', authenticate, async (req, res) => {
  const csrfToken = generateCsrfToken();
  res.cookie(CSRF_COOKIE, csrfToken, csrfCookieOptions());
  return res.json({ success: true, user: publicUser(req.user), csrfToken });
});

// Transitional migration endpoint: exchange a legacy Bearer token (previously
// stored in localStorage) for the new HttpOnly cookie session, so existing users
// are not forced to re-authenticate. Time-boxed — remove once the Bearer
// fallback is retired.
router.post('/exchange', async (req, res) => {
  const authHeader = req.headers.authorization;
  const token = authHeader && authHeader.startsWith('Bearer ') ? authHeader.substring(7) : null;

  if (!token) {
    return res.status(401).json({ success: false, error: 'No token provided' });
  }

  try {
    const decoded = jwt.verify(token, getJwtSecret());
    const csrfToken = setAuthCookies(res, token);
    return res.json({ success: true, csrfToken, user: publicUser(decoded) });
  } catch (error) {
    logger.warn('Token exchange failed:', error.message);
    return res.status(401).json({ success: false, error: 'Invalid token' });
  }
});

module.exports = router;
