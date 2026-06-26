// Global setup for the integration suite: run all migrations against the real
// (disposable) Postgres before any test runs. Idempotent — knex skips migrations
// that have already been applied.
require('./jest.integration.env');
const knexLib = require('knex');
const { createDbConfig } = require('./src/config/dbConfig');

module.exports = async function globalSetup() {
  const knex = knexLib(createDbConfig());
  try {
    await knex.migrate.latest();
    // eslint-disable-next-line no-console
    console.log('[integration] migrations applied against', process.env.DATABASE_URL);
  } finally {
    await knex.destroy();
  }
};
