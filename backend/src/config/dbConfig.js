const baseConnection = {
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 5432),
  user: process.env.DB_USER || 'cybersoc',
  password: process.env.DB_PASSWORD || 'password',
  database: process.env.DB_NAME || 'cybersoc_db',
  ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false
};

function createDbConfig() {
  const connectionString = process.env.DATABASE_URL;

  return {
    client: 'postgresql',
    connection: connectionString
      ? {
          connectionString,
          ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false
        }
      : baseConnection,
    pool: {
      min: 2,
      max: 20,
      acquireTimeoutMillis: 30000,
      createTimeoutMillis: 30000,
      destroyTimeoutMillis: 5000,
      idleTimeoutMillis: 30000,
      reapIntervalMillis: 1000,
      createRetryIntervalMillis: 100
    },
    migrations: {
      directory: './src/migrations',
      tableName: 'knex_migrations'
    },
    seeds: {
      directory: './src/seeds'
    }
  };
}

module.exports = { createDbConfig };
