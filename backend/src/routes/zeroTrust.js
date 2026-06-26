const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const policies = await db('zero_trust_policies').select('*').orderBy('created_at', 'desc');
    const devices = await db('zero_trust_devices').select('*').orderBy('registered_at', 'desc');
    res.json({ success: true, data: { policies, devices }, policies, devices });
  } catch (error) {
    logger.error('Failed to fetch zero trust data:', error);
    res.status(503).json({ success: false, message: 'Zero trust data unavailable', policies: [], devices: [] });
  }
});

router.post('/policies', async (req, res) => {
  try {
    const [policy] = await db('zero_trust_policies')
      .insert({
        id: `policy-${Date.now()}`,
        name: req.body?.name,
        description: req.body?.description || null,
        policy_type: req.body?.policyType || req.body?.policy_type || 'user',
        conditions: req.body?.conditions || {},
        actions: req.body?.actions || {},
        trust_score_threshold: Number(req.body?.trustScoreThreshold || req.body?.trust_score_threshold || 0),
        enabled: req.body?.enabled !== false,
        created_at: new Date(),
        updated_at: new Date()
      })
      .returning('*');

    res.status(201).json({ success: true, data: policy, policy });
  } catch (error) {
    logger.error('Failed to create zero trust policy:', error);
    res.status(503).json({ success: false, message: 'Failed to create zero trust policy' });
  }
});

module.exports = router;
