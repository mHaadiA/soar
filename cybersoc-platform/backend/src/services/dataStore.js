const db = require('../config/database');
const logger = require('../utils/logger');

async function listRows(table, demoKey, orderBy = 'created_at') {
  try {
    const rows = await db(table).select('*').orderBy(orderBy, 'desc');
    return { rows, source: 'database' };
  } catch (error) {
    logger.error(`Failed to read ${table}:`, error.message);
    throw error;
  }
}

async function findRow(table, id, demoKey, idColumn = 'id') {
  try {
    const row = await db(table).where(idColumn, id).first();
    return { row, source: 'database' };
  } catch (error) {
    logger.error(`Failed to read ${table}/${id}:`, error.message);
    throw error;
  }
}

async function dashboardStats() {
  const [threats, assets, intel, integrations, honeypots, alerts] = await Promise.all([
    db('threat_events').count({ count: '*' }).first(),
    db('assets').count({ count: '*' }).first(),
    db('threat_intelligence').count({ count: '*' }).first(),
    db('integrations').count({ count: '*' }).first(),
    db('honeypots').count({ count: '*' }).first(),
    db('alerts').count({ count: '*' }).first()
  ]);

  return {
    totalThreats: Number(threats?.count || 0),
    activeIncidents: await db('threat_events').whereNot('status', 'resolved').count({ count: '*' }).first().then((row) => Number(row?.count || 0)),
    assetsMonitored: Number(assets?.count || 0),
    complianceScore: 94,
    activeThreats: await db('threat_events').where('status', 'active').count({ count: '*' }).first().then((row) => Number(row?.count || 0)),
    honeypots: Number(honeypots?.count || 0),
    iocs: Number(intel?.count || 0),
    integrations: Number(integrations?.count || 0),
    alerts: Number(alerts?.count || 0)
  };
}

module.exports = {
  listRows,
  findRow,
  dashboardStats,
};
