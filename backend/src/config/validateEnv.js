const logger = require('../utils/logger');

// Known weak/placeholder secret values that must never reach a running deployment.
// Compared case-insensitively against the configured value.
const PLACEHOLDERS = new Set([
  'change-this-before-production',
  'changeme',
  'change-me',
  'changethis',
  'password',
  'passw0rd',
  'secret',
  'secret-key',
  'your-secret-key',
  'your-secret',
  'admin',
  'wazuh',
  'kibanaserver',
  'cybersoc_password',
  'misp_password',
  'root_password',
  'admin_password',
  'supersecretforthehive',
]);

function isPlaceholder(value) {
  if (value == null) {
    return false;
  }
  return PLACEHOLDERS.has(String(value).trim().toLowerCase());
}

// Validates the security-critical environment before the server accepts traffic.
// Returns { ok, warnings } on success. On failure it logs a clear, itemised error
// and (by default) exits the process so the backend never silently starts insecure.
function validateEnv({ exitOnError = true, env = process.env } = {}) {
  const errors = [];
  const warnings = [];
  const isProd = env.NODE_ENV === 'production';

  // --- JWT_SECRET: always required, must be strong and non-default --------------
  const jwtSecret = env.JWT_SECRET;
  if (!jwtSecret) {
    errors.push('JWT_SECRET is required (generate with: openssl rand -base64 48).');
  } else if (isPlaceholder(jwtSecret)) {
    errors.push('JWT_SECRET is set to a known default/placeholder — set a unique random value.');
  } else if (jwtSecret.length < 32) {
    (isProd ? errors : warnings).push(
      'JWT_SECRET should be at least 32 characters of high-entropy randomness.'
    );
  }

  // --- Database credentials: DATABASE_URL or discrete DB_* with a real password -
  const databaseUrl = env.DATABASE_URL;
  const dbPassword = env.DB_PASSWORD || env.POSTGRES_PASSWORD;
  if (databaseUrl) {
    const match = /\/\/[^:/?#]+:([^@]*)@/.exec(databaseUrl);
    const urlPassword = match ? decodeURIComponent(match[1]) : '';
    if (!urlPassword) {
      errors.push('DATABASE_URL has no password — set a non-empty database password.');
    } else if (isPlaceholder(urlPassword)) {
      errors.push('DATABASE_URL uses a known default/placeholder password — set a unique value.');
    }
  } else if (!dbPassword) {
    errors.push('Database is not configured: set DATABASE_URL or DB_PASSWORD/POSTGRES_PASSWORD.');
  } else if (isPlaceholder(dbPassword)) {
    errors.push('Database password (DB_PASSWORD/POSTGRES_PASSWORD) is a known default/placeholder — set a unique value.');
  }

  // --- Optional secrets: reject placeholders if present -------------------------
  for (const key of ['SESSION_SECRET', 'INITIAL_ADMIN_PASSWORD']) {
    const value = env[key];
    if (value && isPlaceholder(value)) {
      errors.push(`${key} is set to a known default/placeholder — set a unique value or leave it unset.`);
    }
  }

  warnings.forEach((warning) => logger.warn(`[env] ${warning}`));

  if (errors.length) {
    const message = [
      'Refusing to start: insecure or missing security configuration.',
      ...errors.map((error) => `  - ${error}`),
      'See .env.example and SECRETS_MANAGEMENT.md.',
    ].join('\n');

    if (exitOnError) {
      logger.error(message);
      process.exit(1);
      return undefined;
    }

    const error = new Error(message);
    error.validationErrors = errors;
    throw error;
  }

  return { ok: true, warnings };
}

module.exports = { validateEnv, isPlaceholder, PLACEHOLDERS };
