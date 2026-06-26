const express = require('express');
const { buildCommandCenter } = require('./dashboard');

const router = express.Router();

router.get('/', async (_req, res) => {
  try {
    const payload = await buildCommandCenter();
    res.json({
      success: true,
      data: payload.topology,
      topology: payload.topology,
      warnings: payload.warnings,
      last_updated: payload.last_updated,
      source: payload.topology.mode === 'empty' ? 'degraded' : 'real-backend'
    });
  } catch (error) {
    res.status(503).json({
      success: false,
      data: { mode: 'empty', nodes: [], edges: [], inventory_summary: {} },
      topology: { mode: 'empty', nodes: [], edges: [], inventory_summary: {} },
      warnings: [error.message],
      last_updated: new Date().toISOString(),
      source: 'degraded'
    });
  }
});

module.exports = router;
