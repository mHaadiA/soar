const express = require('express');
const { body, validationResult } = require('express-validator');
const { listRows } = require('../services/dataStore');
const AssetDiscoveryService = require('../services/AssetDiscoveryService');
const VulnerabilityBaselineService = require('../services/VulnerabilityBaselineService');
const db = require('../config/database');
const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const result = await listRows('assets');
    return res.json({
      success: true,
      assets: result.rows || [],
      source: result.source || 'unknown'
    });
  } catch (error) {
    return res.json({
      success: true,
      assets: [],
      source: 'fallback',
      warning: error instanceof Error ? error.message : 'Failed to load assets'
    });
  }
});

const assetDiscovery = new AssetDiscoveryService();
const vulnerabilityBaselineService = new VulnerabilityBaselineService({ emit: () => {} });

const severityRisk = {
  critical: 95,
  high: 80,
  medium: 55,
  low: 30,
  informational: 10
};

async function refreshAssetVulnerabilityRollup(assetId) {
  const openRows = await db('asset_vulnerabilities')
    .where({ asset_id: assetId })
    .whereNotIn('status', ['resolved', 'accepted', 'false_positive']);

  const vulnerabilities = openRows.length;
  const maxRisk = openRows.reduce((score, row) => Math.max(score, severityRisk[row.severity] || 40), 0);

  await db('assets')
    .where({ id: assetId })
    .update({
      vulnerabilities,
      risk_score: vulnerabilities ? maxRisk : 20,
      updated_at: new Date()
    });
}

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

router.post('/', [
  body('name').notEmpty().withMessage('Name is required'),
  body('ip').notEmpty().withMessage('IP address is required')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const now = new Date();
    const [asset] = await db('assets')
      .insert({
        id: req.body.id || `asset-${Date.now()}`,
        name: req.body.name,
        type: req.body.type || 'server',
        ip: req.body.ip,
        status: req.body.status || 'online',
        risk_score: Number(req.body.riskScore || req.body.risk_score || 50),
        last_seen: req.body.lastSeen || req.body.last_seen || now,
        os: req.body.os || 'Unknown',
        location: req.body.location || '',
        owner: req.body.owner || 'Unassigned',
        criticality: req.body.criticality || 'medium',
        vulnerabilities: Number(req.body.vulnerabilities || 0),
        created_at: now,
        updated_at: now
      })
      .returning('*');

    res.status(201).json({
      success: true,
      data: asset,
      asset,
      message: 'Asset discovered successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to discover asset'
    });
  }
});

router.get('/vulnerabilities', async (req, res) => {
  try {
    const vulnerabilities = await db('asset_vulnerabilities')
      .select('*')
      .orderBy('last_seen', 'desc');

    res.json({ success: true, data: vulnerabilities, vulnerabilities });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Asset vulnerabilities unavailable', vulnerabilities: [] });
  }
});

router.post('/scan', [
  body('subnet').notEmpty().withMessage('Subnet is required'),
  body('mode').optional().isIn(['tcp', 'icmp', 'hybrid']).withMessage('mode must be tcp, icmp, or hybrid'),
  body('createAssets').optional().isBoolean().withMessage('createAssets must be a boolean')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const scan = await assetDiscovery.scanSubnet({
      subnet: req.body.subnet,
      ports: req.body.ports,
      mode: req.body.mode || 'tcp',
      createAssets: req.body.createAssets !== false,
      owner: req.body.owner || 'Discovery',
      criticality: req.body.criticality || 'medium',
      location: req.body.location || '',
      os: req.body.os || 'Unknown',
      type: req.body.type || 'server'
    });

    res.status(200).json({
      success: true,
      message: `Subnet scan completed for ${scan.subnet}`,
      ...scan
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      message: error instanceof Error ? error.message : 'Subnet scan failed'
    });
  }
});

router.post('/automation/run', async (req, res) => {
  try {
    const assetIds = Array.isArray(req.body?.assetIds) ? req.body.assetIds : null;
    const result = await vulnerabilityBaselineService.runFullAutomation({ assetIds });
    res.json({
      success: true,
      message: `Automated vulnerability and baseline run completed for ${result.scannedAssets} assets`,
      ...result
    });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to run vulnerability/baseline automation' });
  }
});

router.get('/baseline/deviations', async (req, res) => {
  try {
    const deviations = await db('asset_baseline_deviations')
      .select('*')
      .orderBy('detected_at', 'desc');
    res.json({ success: true, data: deviations, deviations });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Baseline deviations unavailable', deviations: [] });
  }
});

router.get('/baseline/profiles', async (req, res) => {
  try {
    const profiles = await db('asset_baseline_profiles')
      .select('*')
      .orderBy('updated_at', 'desc');
    res.json({ success: true, data: profiles, profiles });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Baseline profiles unavailable', profiles: [] });
  }
});

router.get('/:id/vulnerabilities', async (req, res) => {
  try {
    const vulnerabilities = await db('asset_vulnerabilities')
      .where({ asset_id: req.params.id })
      .orderBy('last_seen', 'desc');

    res.json({ success: true, data: vulnerabilities, vulnerabilities });
  } catch (error) {
    res.status(503).json({ success: false, message: 'Asset vulnerabilities unavailable', vulnerabilities: [] });
  }
});

router.post('/:id/vulnerabilities', [
  body('title').notEmpty().withMessage('Title is required'),
  body('severity').optional().isIn(['critical', 'high', 'medium', 'low', 'informational']),
  body('status').optional().isIn(['open', 'investigating', 'mitigated', 'resolved', 'accepted', 'false_positive'])
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({
        success: false,
        message: 'Validation failed',
        errors: errors.array()
      });
    }

    const asset = await db('assets').where({ id: req.params.id }).first();
    if (!asset) {
      return res.status(404).json({ success: false, message: 'Asset not found' });
    }

    const now = new Date();
    const [vulnerability] = await db('asset_vulnerabilities')
      .insert({
        id: req.body.id || `vuln-${Date.now()}`,
        asset_id: req.params.id,
        cve: req.body.cve || null,
        title: req.body.title,
        severity: req.body.severity || 'medium',
        cvss: req.body.cvss ?? null,
        status: req.body.status || 'open',
        source: req.body.source || 'manual',
        evidence: req.body.evidence || '',
        remediation: req.body.remediation || '',
        detected_at: req.body.detectedAt || req.body.detected_at || now,
        last_seen: req.body.lastSeen || req.body.last_seen || now,
        created_at: now,
        updated_at: now
      })
      .returning('*');

    await refreshAssetVulnerabilityRollup(req.params.id);

    res.status(201).json({ success: true, data: vulnerability, vulnerability });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to create asset vulnerability' });
  }
});

router.patch('/vulnerabilities/:vulnerabilityId', [
  body('severity').optional().isIn(['critical', 'high', 'medium', 'low', 'informational']),
  body('status').optional().isIn(['open', 'investigating', 'mitigated', 'resolved', 'accepted', 'false_positive'])
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ success: false, message: 'Validation failed', errors: errors.array() });
    }

    const existing = await db('asset_vulnerabilities').where({ id: req.params.vulnerabilityId }).first();
    if (!existing) {
      return res.status(404).json({ success: false, message: 'Vulnerability not found' });
    }

    const [vulnerability] = await db('asset_vulnerabilities')
      .where({ id: req.params.vulnerabilityId })
      .update({
        cve: req.body.cve ?? existing.cve,
        title: req.body.title ?? existing.title,
        severity: req.body.severity ?? existing.severity,
        cvss: req.body.cvss ?? existing.cvss,
        status: req.body.status ?? existing.status,
        source: req.body.source ?? existing.source,
        evidence: req.body.evidence ?? existing.evidence,
        remediation: req.body.remediation ?? existing.remediation,
        last_seen: req.body.lastSeen || req.body.last_seen || existing.last_seen,
        updated_at: new Date()
      })
      .returning('*');

    await refreshAssetVulnerabilityRollup(existing.asset_id);

    res.json({ success: true, data: vulnerability, vulnerability });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to update asset vulnerability' });
  }
});

module.exports = router;
