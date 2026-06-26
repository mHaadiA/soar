const express = require('express');
const { listRows } = require('../services/dataStore');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const { rows, source } = await listRows('threat_intelligence', 'intelligence', 'last_seen');
    res.json({ success: true, data: rows, intelligence: rows, source });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Threat intelligence unavailable' });
  }
});

module.exports = router;
