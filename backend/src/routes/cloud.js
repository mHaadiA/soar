const express = require('express');
const { listRows } = require('../services/dataStore');

const router = express.Router();

router.get('/resources', async (req, res) => {
  try {
    const { rows, source } = await listRows('cloud_resources', 'cloudResources', 'created_at');
    res.json({ success: true, data: rows, resources: rows, source });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Cloud resources unavailable' });
  }
});

module.exports = router;
