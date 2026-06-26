const express = require('express');
const { listRows } = require('../services/dataStore');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const { rows, source } = await listRows('honeypots', 'honeypots', 'last_activity');
    res.json({ success: true, data: rows, honeypots: rows, source });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Honeypots unavailable' });
  }
});

module.exports = router;
