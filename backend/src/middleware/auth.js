const jwt = require('jsonwebtoken');
const logger = require('../utils/logger');
const { AUTH_COOKIE, parseCookieHeader } = require('../utils/cookies');

function getJwtSecret() {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error('JWT_SECRET is required');
  }

  return secret;
}

// Resolve the JWT from the HttpOnly cookie first (browser sessions), then fall
// back to an Authorization: Bearer header for API clients / the transition period.
function getTokenFromRequest(req) {
  if (req.cookies && req.cookies[AUTH_COOKIE]) {
    return req.cookies[AUTH_COOKIE];
  }

  const authHeader = req.headers && req.headers.authorization;
  if (authHeader && authHeader.startsWith('Bearer ')) {
    return authHeader.substring(7);
  }

  return null;
}

const authenticate = async (req, res, next) => {
  try {
    const token = getTokenFromRequest(req);

    if (!token) {
      return res.status(401).json({ error: 'No token provided' });
    }

    try {
      const decoded = jwt.verify(token, getJwtSecret());
      req.user = decoded;
      next();
    } catch (error) {
      logger.warn('Invalid token:', error.message);
      return res.status(401).json({ error: 'Invalid token' });
    }
  } catch (error) {
    logger.error('Authentication error:', error);
    return res.status(500).json({ error: 'Authentication failed' });
  }
};

const socketAuth = async (socket, next) => {
  try {
    // Prefer the handshake auth token; fall back to the auth cookie sent with the
    // WebSocket upgrade request.
    let token = socket.handshake.auth && socket.handshake.auth.token;
    if (!token && socket.handshake.headers && socket.handshake.headers.cookie) {
      token = parseCookieHeader(socket.handshake.headers.cookie)[AUTH_COOKIE];
    }

    if (!token) {
      return next(new Error('Authentication error: No token provided'));
    }

    try {
      const decoded = jwt.verify(token, getJwtSecret());
      socket.user = decoded;
      next();
    } catch (error) {
      logger.warn('Invalid socket token:', error.message);
      return next(new Error('Authentication error: Invalid token'));
    }
  } catch (error) {
    logger.error('Socket authentication error:', error);
    return next(new Error('Authentication error'));
  }
};

const authorize = (roles = []) => {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Unauthorized' });
    }

    if (roles.length && !roles.includes(req.user.role)) {
      return res.status(403).json({ error: 'Forbidden: Insufficient permissions' });
    }

    next();
  };
};

module.exports = {
  authenticate,
  socketAuth,
  authorize
};
