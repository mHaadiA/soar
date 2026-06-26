const express = require('express');
const { listRows } = require('../services/dataStore');
const db = require('../config/database');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const { rows, source } = await listRows('alerts', 'alerts', 'created_at');
    res.json({ success: true, data: rows, alerts: rows, source });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Alerts unavailable' });
  }
});

router.get('/correlated', async (req, res) => {
  try {
    const correlated = await db('correlated_alerts')
      .select('*')
      .orderBy('created_at', 'desc');

    res.json({ success: true, data: correlated, alerts: correlated, source: 'database' });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Correlated alerts unavailable' });
  }
});

module.exports = router;
