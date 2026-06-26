const express = require('express');
const { listRows, findRow } = require('../services/dataStore');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const { rows } = await listRows('forensic_cases', null, 'opened_at');
    res.json({ success: true, data: rows, cases: rows });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Forensic cases unavailable', cases: [] });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const { row } = await findRow('forensic_cases', req.params.id, null);
    res.status(row ? 200 : 404).json({ success: Boolean(row), data: row, case: row });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Forensic case unavailable', case: null });
  }
});

module.exports = router;
