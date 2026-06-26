const express = require('express');
const { dashboardStats } = require('../services/dataStore');
const router = express.Router();

router.get('/stats', async (req, res) => {
  try {
    const stats = await dashboardStats();
    res.json(stats);
  } catch (error) {
    res.status(503).json({
      success: false,
      message: 'Dashboard data unavailable'
    });
  }
});

module.exports = router;
