const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/metrics', async (req, res) => {
  try {
    const [threats, assets, integrations, users, frameworks, hunts, reports] = await Promise.all([
      db('threat_events').count({ count: '*' }).first(),
      db('assets').count({ count: '*' }).first(),
      db('integrations').count({ count: '*' }).first(),
      db('users').count({ count: '*' }).first(),
      db('compliance_frameworks').count({ count: '*' }).first(),
      db('threat_hunts').count({ count: '*' }).first(),
      db('generated_reports').count({ count: '*' }).first()
    ]);

    const metrics = [
      {
        id: 'metric-threats',
        metricName: 'Security Incidents',
        metricType: 'security',
        value: Number(threats?.count || 0),
        targetValue: 0,
        unit: 'incidents',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-compliance',
        metricName: 'Compliance Frameworks',
        metricType: 'compliance',
        value: Number(frameworks?.count || 0),
        targetValue: 0,
        unit: 'frameworks',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-operations',
        metricName: 'Monitored Assets',
        metricType: 'operational',
        value: Number(assets?.count || 0),
        targetValue: 0,
        unit: 'assets',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-collaboration',
        metricName: 'Active Users',
        metricType: 'operational',
        value: Number(users?.count || 0),
        targetValue: 0,
        unit: 'users',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-hunts',
        metricName: 'Threat Hunts',
        metricType: 'security',
        value: Number(hunts?.count || 0),
        targetValue: 0,
        unit: 'hunts',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-reports',
        metricName: 'Reports Generated',
        metricType: 'operational',
        value: Number(reports?.count || 0),
        targetValue: 0,
        unit: 'reports',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      },
      {
        id: 'metric-integrations',
        metricName: 'Connected Integrations',
        metricType: 'operational',
        value: Number(integrations?.count || 0),
        targetValue: 0,
        unit: 'integrations',
        trend: 'stable',
        periodStart: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000),
        periodEnd: new Date()
      }
    ];

    res.json({ success: true, data: metrics, metrics });
  } catch (error) {
    logger.error('Failed to fetch executive metrics:', error);
    res.status(503).json({ success: false, message: 'Executive metrics unavailable', metrics: [] });
  }
});

module.exports = router;
