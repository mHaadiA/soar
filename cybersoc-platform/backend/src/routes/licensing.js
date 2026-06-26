const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const license = await db('licenses').select('*').orderBy('created_at', 'desc').first();
    if (!license) {
      return res.json({ success: true, data: null, license: null });
    }

    res.json({ success: true, data: license, license });
  } catch (error) {
    logger.error('Failed to fetch license data:', error);
    res.status(503).json({ success: false, message: 'License data unavailable', license: null });
  }
});

router.post('/', async (req, res) => {
  try {
    const [license] = await db('licenses')
      .insert({
        id: `license-${Date.now()}`,
        license_key: req.body?.licenseKey || req.body?.license_key,
        license_type: req.body?.licenseType || req.body?.license_type || 'enterprise',
        max_users: req.body?.maxUsers || req.body?.max_users || null,
        max_agents: req.body?.maxAgents || req.body?.max_agents || null,
        features: req.body?.features || [],
        issued_to: req.body?.issuedTo || req.body?.issued_to || 'Unknown',
        issued_at: req.body?.issuedAt || req.body?.issued_at || new Date(),
        expires_at: req.body?.expiresAt || req.body?.expires_at || new Date(),
        status: req.body?.status || 'active',
        used_users: Number(req.body?.usedUsers || req.body?.used_users || 0),
        used_agents: Number(req.body?.usedAgents || req.body?.used_agents || 0),
        created_at: new Date(),
        updated_at: new Date()
      })
      .returning('*');

    res.status(201).json({ success: true, data: license, license });
  } catch (error) {
    logger.error('Failed to create license:', error);
    res.status(503).json({ success: false, message: 'Failed to create license' });
  }
});

module.exports = router;
