const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const hunts = await db('threat_hunts').select('*').orderBy('started_at', 'desc');
    const queries = await db('hunting_queries').select('*').orderBy('created_at', 'desc');
    res.json({ success: true, data: { hunts, queries }, hunts, queries });
  } catch (error) {
    logger.error('Failed to fetch threat hunting data:', error);
    res.status(503).json({ success: false, message: 'Threat hunting data unavailable', hunts: [], queries: [] });
  }
});

router.post('/hunts', async (req, res) => {
  try {
    const [hunt] = await db('threat_hunts')
      .insert({
        id: `hunt-${Date.now()}`,
        hunt_name: req.body?.huntName || req.body?.hunt_name,
        description: req.body?.description || null,
        hypothesis: req.body?.hypothesis,
        status: req.body?.status || 'planning',
        priority: req.body?.priority || 'medium',
        started_at: req.body?.startedAt || req.body?.started_at || new Date(),
        completed_at: req.body?.completedAt || req.body?.completed_at || null,
        hunter_id: req.body?.hunterId || req.body?.hunter_id || null,
        findings_count: Number(req.body?.findingsCount || req.body?.findings_count || 0),
        queries_executed: Number(req.body?.queriesExecuted || req.body?.queries_executed || 0),
        created_at: new Date(),
        updated_at: new Date()
      })
      .returning('*');

    res.status(201).json({ success: true, data: hunt, hunt });
  } catch (error) {
    logger.error('Failed to create threat hunt:', error);
    res.status(503).json({ success: false, message: 'Failed to create threat hunt' });
  }
});

module.exports = router;
