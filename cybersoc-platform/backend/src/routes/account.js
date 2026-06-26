const express = require('express');
const bcrypt = require('bcryptjs');
const { Pool } = require('pg');

const router = express.Router();

const pool = new Pool({
  host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
  port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
  user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
  password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
  database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
});

function isStrongPassword(password) {
  if (typeof password !== 'string') return false;
  if (password.length < 12) return false;
  if (!/[a-z]/.test(password)) return false;
  if (!/[A-Z]/.test(password)) return false;
  if (!/[0-9]/.test(password)) return false;
  if (!/[^A-Za-z0-9]/.test(password)) return false;
  return true;
}

router.post('/change-password', async (req, res) => {
  const body = req.body || {};
  const email = String(req.user?.email || body.email || '').trim().toLowerCase();
  const currentPassword = String(body.currentPassword || '');
  const newPassword = String(body.newPassword || '');
  const confirmPassword = String(body.confirmPassword || '');
  let client = null;

  try {
    if (!email) {
      return res.status(400).json({ success: false, message: 'Email is required.' });
    }

    if (!currentPassword || !newPassword || !confirmPassword) {
      return res.status(400).json({
        success: false,
        message: 'Current password, new password, and confirmation are required.',
      });
    }

    if (newPassword !== confirmPassword) {
      return res.status(400).json({
        success: false,
        message: 'New password and confirmation do not match.',
      });
    }

    if (currentPassword === newPassword) {
      return res.status(400).json({
        success: false,
        message: 'New password must be different from the current password.',
      });
    }

    if (!isStrongPassword(newPassword)) {
      return res.status(400).json({
        success: false,
        message: 'Password must be at least 12 characters and include uppercase, lowercase, number, and symbol.',
      });
    }

    client = await pool.connect();

    const userResult = await client.query(
      `
      select id, email, password_hash, status
      from users
      where lower(email) = lower($1)
      limit 1
      `,
      [email]
    );

    if (userResult.rowCount === 0) {
      return res.status(404).json({ success: false, message: 'User not found.' });
    }

    const user = userResult.rows[0];

    if (String(user.status || '').toLowerCase() !== 'active') {
      return res.status(403).json({ success: false, message: 'User account is not active.' });
    }

    const validCurrentPassword = await bcrypt.compare(currentPassword, user.password_hash || '');

    if (!validCurrentPassword) {
      return res.status(401).json({ success: false, message: 'Current password is incorrect.' });
    }

    const newHash = await bcrypt.hash(newPassword, 12);

    await client.query('begin');

    await client.query(
      `
      update users
      set password_hash = $1,
          updated_at = now()
      where id = $2
      `,
      [newHash, user.id]
    );

    await client.query(`
      create table if not exists soc_user_security_audit (
        id bigserial primary key,
        user_email text not null,
        event_type text not null,
        event_status text not null,
        source_ip text,
        user_agent text,
        created_at timestamptz not null default now()
      )
    `);

    await client.query(
      `
      insert into soc_user_security_audit (
        user_email,
        event_type,
        event_status,
        source_ip,
        user_agent
      )
      values ($1, 'password_change', 'success', $2, $3)
      `,
      [
        user.email,
        req.headers['x-forwarded-for'] || req.socket?.remoteAddress || null,
        req.headers['user-agent'] || null,
      ]
    );

    await client.query('commit');

    return res.json({
      success: true,
      message: 'Password changed successfully. Please sign out and sign in again.',
      generatedAt: new Date().toISOString(),
      data: {
        email: user.email,
        requireRelogin: true,
      },
    });
  } catch (err) {
    try {
      if (client) {
        await client.query('rollback');
      }
    } catch (_) {}

    console.error('change-password failed:', err);

    const statusCode = client ? 500 : 503;
    return res.status(statusCode).json({
      success: false,
      message: client ? 'Password change failed.' : 'Password change backend unavailable.',
    });
  } finally {
    if (client) {
      client.release();
    }
  }
});

module.exports = router;
