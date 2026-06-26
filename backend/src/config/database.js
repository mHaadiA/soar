const knex = require('knex');
const logger = require('../utils/logger');
const { createDbConfig } = require('./dbConfig');

const db = knex(createDbConfig());
let connected = false;
let connectionCheckInFlight = null;

async function checkConnection() {
  if (connectionCheckInFlight) {
    return connectionCheckInFlight;
  }

  connectionCheckInFlight = db
    .raw('SELECT 1')
    .then(() => {
      connected = true;
      return true;
    })
    .catch((err) => {
      logger.warn('Database connection check failed:', err.message);
      connected = false;
      return false;
    })
    .finally(() => {
      connectionCheckInFlight = null;
    });

  return connectionCheckInFlight;
}

checkConnection().then((ready) => {
  if (ready) {
    logger.info('Database connection established successfully');
  }
});

module.exports = db;
module.exports.isConnected = () => connected;
module.exports.checkConnection = checkConnection;
module.exports.close = () => db.destroy();
