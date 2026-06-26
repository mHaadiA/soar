const logger = require('../utils/logger');

// Backend error tracking behind an env flag. @sentry/node is an OPTIONAL
// dependency: error tracking is a no-op unless SENTRY_DSN is set AND the package
// is installed (`npm install @sentry/node`). This keeps the default install lean
// and tests free of any external network dependency.
let sentry = null;
let initialized = false;

function initSentry() {
  if (initialized) {
    return sentry;
  }
  initialized = true;

  const dsn = process.env.SENTRY_DSN;
  if (!dsn) {
    return null;
  }

  try {
    // eslint-disable-next-line global-require, import/no-unresolved
    sentry = require('@sentry/node');
    sentry.init({
      dsn,
      environment: process.env.NODE_ENV || 'development',
      tracesSampleRate: Number(process.env.SENTRY_TRACES_SAMPLE_RATE || 0)
    });
    logger.info('Sentry error tracking initialized');
  } catch (error) {
    logger.warn(
      'SENTRY_DSN is set but @sentry/node is not installed — run `npm install @sentry/node` to enable error tracking'
    );
    sentry = null;
  }

  return sentry;
}

function captureException(error, context) {
  if (!sentry) {
    return;
  }
  try {
    sentry.captureException(error, context ? { extra: context } : undefined);
  } catch {
    /* never let error reporting throw */
  }
}

function isEnabled() {
  return Boolean(sentry);
}

module.exports = { initSentry, captureException, isEnabled };
