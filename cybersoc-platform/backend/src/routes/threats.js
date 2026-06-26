const express = require('express');
const { listRows, findRow } = require('../services/dataStore');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const { rows, source } = await listRows('threat_events', 'threatEvents', 'timestamp');
    res.json({ success: true, data: rows, threats: rows, source });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Threat events unavailable' });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const { row } = await findRow('threat_events', req.params.id, 'threatEvents');
    res.status(row ? 200 : 404).json({ success: Boolean(row), data: row, threat: row });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Threat detail unavailable', threat: null });
  }
});

module.exports = router;
