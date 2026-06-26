jest.mock('../utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn()
}));

const { validateEnv, isPlaceholder } = require('./validateEnv');

function baseEnv(overrides = {}) {
  return {
    NODE_ENV: 'production',
    JWT_SECRET: 'k4kq7Yt0r2v8B1n6X3z9W5c7E2a4S6d8F0g1H3j5K7l9M1n3P5q7R9s',
    POSTGRES_PASSWORD: 'a-strong-db-password',
    ...overrides
  };
}

describe('validateEnv', () => {
  it('passes with strong, non-default secrets', () => {
    const result = validateEnv({ exitOnError: false, env: baseEnv() });
    expect(result).toEqual({ ok: true, warnings: [] });
  });

  it('throws when JWT_SECRET is missing', () => {
    expect(() => validateEnv({ exitOnError: false, env: baseEnv({ JWT_SECRET: '' }) }))
      .toThrow(/JWT_SECRET is required/);
  });

  it('throws when JWT_SECRET is a known placeholder', () => {
    expect(() =>
      validateEnv({ exitOnError: false, env: baseEnv({ JWT_SECRET: 'change-this-before-production' }) })
    ).toThrow(/JWT_SECRET is set to a known default/);
  });

  it('throws when the database password is a placeholder', () => {
    expect(() =>
      validateEnv({ exitOnError: false, env: baseEnv({ POSTGRES_PASSWORD: 'cybersoc_password' }) })
    ).toThrow(/Database password/);
  });

  it('throws when no database configuration is present', () => {
    const env = baseEnv();
    delete env.POSTGRES_PASSWORD;
    expect(() => validateEnv({ exitOnError: false, env })).toThrow(/Database is not configured/);
  });

  it('detects a placeholder password embedded in DATABASE_URL', () => {
    const env = baseEnv({ DATABASE_URL: 'postgresql://cybersoc:change-this-before-production@db:5432/cybersoc_db' });
    delete env.POSTGRES_PASSWORD;
    expect(() => validateEnv({ exitOnError: false, env })).toThrow(/DATABASE_URL uses a known default/);
  });

  it('rejects placeholder optional secrets when set', () => {
    expect(() =>
      validateEnv({ exitOnError: false, env: baseEnv({ SESSION_SECRET: 'change-this-before-production' }) })
    ).toThrow(/SESSION_SECRET is set to a known default/);
  });

  it('aggregates multiple failures into one error', () => {
    expect(() =>
      validateEnv({ exitOnError: false, env: { NODE_ENV: 'production' } })
    ).toThrow(/JWT_SECRET[\s\S]*Database/);
  });

  it('flags known placeholder values via isPlaceholder', () => {
    expect(isPlaceholder('admin')).toBe(true);
    expect(isPlaceholder('CHANGE-THIS-BEFORE-PRODUCTION')).toBe(true);
    expect(isPlaceholder('a-genuinely-random-value')).toBe(false);
  });
});
