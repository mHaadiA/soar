// Environment defaults for the integration suite. Applied in BOTH the global
// setup (migrations) and each worker so they target the same database. Override
// any of these via real env vars (CI sets DATABASE_URL to its service container).
process.env.NODE_ENV = process.env.NODE_ENV || 'test';
process.env.DATABASE_URL =
  process.env.DATABASE_URL || 'postgresql://cybersoc:cybersoc@localhost:5432/cybersoc_test';
process.env.INITIAL_ADMIN_PASSWORD = process.env.INITIAL_ADMIN_PASSWORD || 'IntegrationAdminPw123!';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'integration-test-jwt-secret-please-change';
// Bind the syslog listener to an ephemeral port so it never clashes with a real one.
process.env.SYSLOG_PORT = process.env.SYSLOG_PORT || '0';
// Cookies over plain http in tests.
process.env.COOKIE_SECURE = process.env.COOKIE_SECURE || 'false';
process.env.REDIS_URL = process.env.REDIS_URL || 'redis://localhost:6379';
