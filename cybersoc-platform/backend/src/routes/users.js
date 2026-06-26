const express = require('express');
const bcrypt = require('bcryptjs');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const users = await db('users')
      .select('id', 'email', 'full_name', 'department', 'title', 'role', 'status', 'last_login', 'created_at', 'updated_at')
      .orderBy('created_at', 'desc');
    res.json({ success: true, data: users, users });
  } catch (error) {
    logger.error('Failed to fetch users:', error);
    res.status(503).json({ success: false, message: 'Users unavailable', users: [] });
  }
});

router.post('/', async (req, res) => {
  try {
    const email = req.body?.email;
    const password = req.body?.password;
    const fullName = req.body?.fullName || req.body?.name || email;

    if (!email || !password) {
      return res.status(400).json({ success: false, message: 'Email and password are required' });
    }

    const existing = await db('users').whereRaw('lower(email) = lower(?)', [email]).first();
    if (existing) {
      return res.status(409).json({ success: false, message: 'User already exists' });
    }

    const passwordHash = await bcrypt.hash(password, 12);
    const [created] = await db('users')
      .insert({
        id: `user-${Date.now()}`,
        email,
        password_hash: passwordHash,
        full_name: fullName,
        department: req.body?.department || 'Security',
        title: req.body?.title || 'Analyst',
        role: req.body?.role || 'analyst',
        status: req.body?.status || 'active',
        created_at: new Date(),
        updated_at: new Date()
      })
      .returning('*');

    const safeUser = {
      id: created.id,
      email: created.email,
      full_name: created.full_name,
      department: created.department,
      title: created.title,
      role: created.role,
      status: created.status,
      last_login: created.last_login,
      created_at: created.created_at,
      updated_at: created.updated_at
    };

    res.status(201).json({ success: true, data: safeUser, user: safeUser });
  } catch (error) {
    logger.error('Failed to create user:', error);
    res.status(503).json({ success: false, message: 'Failed to create user' });
  }
});

module.exports = router;
