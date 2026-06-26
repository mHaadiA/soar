const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const roles = await db('roles').select('*').orderBy('created_at', 'desc');
    res.json({ success: true, data: roles, roles });
  } catch (error) {
    logger.error('Failed to fetch roles:', error);
    res.status(503).json({ success: false, message: 'Roles unavailable', roles: [] });
  }
});

module.exports = router;
