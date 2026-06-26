const express = require('express');
const { body, validationResult } = require('express-validator');
const { listRows } = require('../services/dataStore');
const AssetDiscoveryService = require('../services/AssetDiscoveryService');
const db = require('../config/database');
const router = express.Router();
const assetDiscovery = new AssetDiscoveryService();

// ... existing router.get('/') and router.post('/') ...

router.get('/summary', async (req, res) => {
  try {
    const total = await db('assets').count('* as count').first();
    const online = await db('assets').where('status', 'online').count('* as count').first();
    const highRisk = await db('assets').where('risk_score', '>=', 80).count('* as count').first();
    const vulnerable = await db('assets').where('vulnerabilities', '>', 0).count('* as count').first();
    const baselineDrift = await db('asset_baseline_deviations').countDistinct('asset_id as count').first();

    res.json({
      success: true,
      data: {
        total: Number(total.count),
        online: Number(online.count),
        offline: Number(total.count) - Number(online.count),
        highRisk: Number(highRisk.count),
        vulnerable: Number(vulnerable.count),
        baselineDrift: Number(baselineDrift.count)
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Summary unavailable' });
  }
});

router.get('/:id/logs', async (req, res) => {
    try {
        const asset = await db('assets').where({ id: req.params.id }).first();
        if (!asset) return res.status(404).json({ success: false, message: 'Asset not found' });
        
        // Fetch logs mapped to this IP or hostname
        const logs = await db('threat_events')
            .where('source', asset.ip)
            .orWhere('description', 'like', `%${asset.hostname}%`)
            .orderBy('timestamp', 'desc')
            .limit(100);
            
        res.json({ success: true, data: logs });
    } catch (error) {
        res.status(500).json({ success: false, message: 'Logs unavailable' });
    }
});

module.exports = router;
