const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

function signToken(user) {
  if (!process.env.JWT_SECRET) {
    throw new Error('JWT_SECRET is required');
  }

  return jwt.sign(user, process.env.JWT_SECRET, {
    expiresIn: '8h'
  });
}

router.post('/login', async (req, res) => {
  const email = req.body?.email;
  const password = req.body?.password;

  if (!email || !password) {
    return res.status(400).json({ success: false, error: 'Email and password are required' });
  }

  try {
    const userRow = await db('users').whereRaw('lower(email) = lower(?)', [email]).first();

    if (!userRow) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }

    const validPassword = await bcrypt.compare(password, userRow.password_hash);
    if (!validPassword) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }

    const user = {
      id: userRow.id,
      email: userRow.email,
      role: userRow.role,
      name: userRow.full_name || userRow.email,
      department: userRow.department,
      title: userRow.title
    };

    await db('users')
      .where('id', userRow.id)
      .update({ last_login: new Date(), updated_at: new Date() });

    return res.json({ success: true, token: signToken(user), user });
  } catch (error) {
    logger.error('Failed to authenticate user:', error);
    return res.status(503).json({ success: false, error: 'Authentication service unavailable' });
  }
});

router.post('/register', async (req, res) => {
  return res.status(403).json({
    success: false,
    error: 'Public registration is disabled. Create users from User Management.'
  });
});

router.post('/logout', async (req, res) => {
  res.json({ success: true });
});

module.exports = router;
