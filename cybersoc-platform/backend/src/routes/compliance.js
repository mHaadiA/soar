const express = require('express');
const { body, validationResult } = require('express-validator');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

function safeCount(value) {
  return Number(value?.count || 0);
}

function assessmentStatus(result) {
  if (result === 'pass') return 'compliant';
  if (result === 'fail') return 'non_compliant';
  if (result === 'not_applicable') return 'not_applicable';
  return 'partial';
}

function assessmentScore(status) {
  if (status === 'compliant') return 100;
  if (status === 'partial') return 50;
  if (status === 'not_applicable') return null;
  return 0;
}

async function evaluateControl(control) {
  const verificationType = control.verification_type || 'manual';

  if (verificationType === 'asset_inventory') {
    const assetCount = safeCount(await db('assets').count({ count: '*' }).first());
    const staleAssets = safeCount(await db('assets')
      .where('last_seen', '<', db.raw("now() - interval '30 days'"))
      .count({ count: '*' })
      .first());

    return {
      result: assetCount === 0 ? 'fail' : staleAssets > 0 ? 'partial' : 'pass',
      sourceType: 'assets',
      sourceId: null,
      summary: assetCount === 0
        ? 'No assets are inventoried.'
        : `${assetCount} assets inventoried; ${staleAssets} stale for more than 30 days.`,
      details: { asset_count: assetCount, stale_assets_30d: staleAssets }
    };
  }

  if (verificationType === 'vulnerability_management') {
    const openCount = safeCount(await db('asset_vulnerabilities')
      .whereNotIn('status', ['resolved', 'accepted', 'false_positive'])
      .count({ count: '*' })
      .first());
    const highRiskCount = safeCount(await db('asset_vulnerabilities')
      .whereIn('severity', ['critical', 'high'])
      .whereNotIn('status', ['resolved', 'accepted', 'false_positive'])
      .count({ count: '*' })
      .first());

    return {
      result: highRiskCount > 0 ? 'fail' : openCount > 0 ? 'partial' : 'pass',
      sourceType: 'asset_vulnerabilities',
      sourceId: null,
      summary: `${openCount} open vulnerabilities; ${highRiskCount} open high/critical findings.`,
      details: { open_vulnerabilities: openCount, high_or_critical_open: highRiskCount }
    };
  }

  if (verificationType === 'integration_health') {
    const integrationCount = safeCount(await db('integrations').count({ count: '*' }).first());
    const connectedCount = safeCount(await db('integrations').where({ status: 'connected' }).count({ count: '*' }).first());

    return {
      result: integrationCount === 0 ? 'fail' : connectedCount === integrationCount ? 'pass' : 'partial',
      sourceType: 'integrations',
      sourceId: null,
      summary: `${connectedCount} of ${integrationCount} integrations are connected.`,
      details: { integration_count: integrationCount, connected_count: connectedCount }
    };
  }

  if (verificationType === 'syslog_ingestion') {
    const syslogIntegrations = safeCount(await db('integrations').where({ type: 'syslog' }).count({ count: '*' }).first());
    const receivedEvents = safeCount(await db('integrations').where({ type: 'syslog' }).sum({ count: 'events_received' }).first());
    const recentThreatEvents = safeCount(await db('threat_events')
      .where('timestamp', '>', db.raw("now() - interval '24 hours'"))
      .count({ count: '*' })
      .first());

    return {
      result: syslogIntegrations === 0 ? 'fail' : receivedEvents > 0 || recentThreatEvents > 0 ? 'pass' : 'partial',
      sourceType: 'integrations',
      sourceId: null,
      summary: `${syslogIntegrations} syslog integrations; ${receivedEvents} received integration events; ${recentThreatEvents} recent threat events.`,
      details: { syslog_integrations: syslogIntegrations, events_received: receivedEvents, threat_events_24h: recentThreatEvents }
    };
  }

  if (verificationType === 'incident_response') {
    const openIncidents = safeCount(await db('incidents').whereNotIn('status', ['resolved']).count({ count: '*' }).first());
    const totalIncidents = safeCount(await db('incidents').count({ count: '*' }).first());

    return {
      result: totalIncidents === 0 ? 'partial' : openIncidents > 0 ? 'partial' : 'pass',
      sourceType: 'incidents',
      sourceId: null,
      summary: `${totalIncidents} incidents recorded; ${openIncidents} currently open.`,
      details: { incident_count: totalIncidents, open_incidents: openIncidents }
    };
  }

  return {
    result: 'partial',
    sourceType: 'manual',
    sourceId: null,
    summary: 'Manual evidence is required for this control.',
    details: { verification_type: verificationType }
  };
}

router.get('/frameworks', async (req, res) => {
  try {
    const [frameworks, controls, assessments, evidence] = await Promise.all([
      db('compliance_frameworks').select('*').orderBy('created_at', 'desc'),
      db('compliance_controls').select('*').orderBy(['framework_id', 'control_id']),
      db('compliance_assessments').select('*').orderBy('assessment_date', 'desc'),
      db('compliance_evidence').select('*').orderBy('collected_at', 'desc')
    ]);

    res.json({ success: true, data: frameworks, frameworks, controls, assessments, evidence });
  } catch (error) {
    logger.error('Failed to fetch compliance frameworks:', error);
    res.status(503).json({ success: false, message: 'Compliance frameworks unavailable', frameworks: [], controls: [], assessments: [], evidence: [] });
  }
});

router.post('/frameworks', async (req, res) => {
  try {
    const [framework] = await db('compliance_frameworks')
      .insert({
        id: req.body?.id || `framework-${Date.now()}`,
        framework_name: req.body?.frameworkName || req.body?.framework_name,
        framework_code: req.body?.frameworkCode || req.body?.framework_code,
        version: req.body?.version || null,
        description: req.body?.description || null,
        authority: req.body?.authority || null,
        category: req.body?.category || 'industry',
        enabled: req.body?.enabled !== false,
        controls_count: Number(req.body?.controlsCount || req.body?.controls_count || 0),
        last_assessment: req.body?.lastAssessment || req.body?.last_assessment || null,
        created_at: new Date(),
        updated_at: new Date()
      })
      .returning('*');

    res.status(201).json({ success: true, data: framework, framework });
  } catch (error) {
    logger.error('Failed to create compliance framework:', error);
    res.status(503).json({ success: false, message: 'Failed to create compliance framework' });
  }
});

router.post('/controls', [
  body('frameworkId').notEmpty().withMessage('frameworkId is required'),
  body('controlId').notEmpty().withMessage('controlId is required'),
  body('controlName').notEmpty().withMessage('controlName is required')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ success: false, message: 'Validation failed', errors: errors.array() });
    }

    const now = new Date();
    const [control] = await db('compliance_controls')
      .insert({
        id: req.body.id || `control-${Date.now()}`,
        framework_id: req.body.frameworkId,
        control_id: req.body.controlId,
        control_name: req.body.controlName,
        description: req.body.description || '',
        category: req.body.category || '',
        verification_type: req.body.verificationType || req.body.verification_type || 'manual',
        evidence_query: req.body.evidenceQuery || req.body.evidence_query || {},
        implementation_guidance: req.body.implementationGuidance || req.body.implementation_guidance || '',
        testing_procedures: req.body.testingProcedures || req.body.testing_procedures || '',
        required: req.body.required !== false,
        automated: Boolean(req.body.automated),
        enabled: req.body.enabled !== false,
        created_at: now,
        updated_at: now
      })
      .returning('*');

    const [{ count }] = await db('compliance_controls').where({ framework_id: req.body.frameworkId }).count({ count: '*' });
    await db('compliance_frameworks')
      .where({ id: req.body.frameworkId })
      .update({ controls_count: Number(count), updated_at: now });

    res.status(201).json({ success: true, data: control, control });
  } catch (error) {
    logger.error('Failed to create compliance control:', error);
    res.status(503).json({ success: false, message: 'Failed to create compliance control' });
  }
});

router.post('/verify', async (req, res) => {
  try {
    const frameworkId = req.body?.frameworkId || req.body?.framework_id;
    const query = db('compliance_controls').where({ enabled: true });
    if (frameworkId) {
      query.andWhere({ framework_id: frameworkId });
    }

    const controls = await query.orderBy(['framework_id', 'control_id']);
    if (!controls.length) {
      return res.status(400).json({ success: false, message: 'No enabled compliance controls are configured for verification' });
    }

    const now = new Date();
    const evidenceRows = [];
    const assessmentRows = [];

    for (const control of controls) {
      const evaluation = await evaluateControl(control);
      const status = assessmentStatus(evaluation.result);

      evidenceRows.push({
        id: `evidence-${control.id}-${Date.now()}-${evidenceRows.length}`,
        framework_id: control.framework_id,
        control_id: control.control_id,
        source_type: evaluation.sourceType,
        source_id: evaluation.sourceId,
        result: evaluation.result,
        summary: evaluation.summary,
        details: evaluation.details,
        collected_at: now,
        created_at: now,
        updated_at: now
      });

      assessmentRows.push({
        id: `assessment-${control.id}-${Date.now()}-${assessmentRows.length}`,
        framework_id: control.framework_id,
        control_name: control.control_name,
        control_id: control.control_id,
        status,
        assessment_date: now,
        assessor_id: req.user?.id || 'system',
        score: assessmentScore(status),
        findings: evaluation.summary,
        remediation_plan: status === 'compliant' ? '' : 'Review failed or partial evidence and attach remediation owner/date.',
        next_assessment_date: new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000),
        created_at: now,
        updated_at: now
      });
    }

    await db.batchInsert('compliance_evidence', evidenceRows, 50);
    await db.batchInsert('compliance_assessments', assessmentRows, 50);

    const frameworkIds = [...new Set(controls.map((control) => control.framework_id))];
    await db('compliance_frameworks').whereIn('id', frameworkIds).update({ last_assessment: now, updated_at: now });

    res.json({
      success: true,
      message: `Verified ${controls.length} controls against live platform data`,
      controlsVerified: controls.length,
      assessments: assessmentRows,
      evidence: evidenceRows
    });
  } catch (error) {
    logger.error('Failed to verify compliance:', error);
    res.status(503).json({ success: false, message: 'Compliance verification failed' });
  }
});

module.exports = router;
