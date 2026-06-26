const express = require('express');
const db = require('../config/database');
const logger = require('../utils/logger');

const router = express.Router();

router.get('/', async (req, res) => {
  try {
    const templates = await db('report_templates').select('*').orderBy('created_at', 'desc');
    const reports = await db('generated_reports').select('*').orderBy('generated_at', 'desc');
    res.json({ success: true, data: { templates, reports }, templates, reports });
  } catch (error) {
    logger.error('Failed to fetch reports:', error);
    res.status(503).json({ success: false, message: 'Reports unavailable', templates: [], reports: [] });
  }
});

router.post('/templates', async (req, res) => {
  try {
    const [template] = await db('report_templates')
      .insert({
        id: `template-${Date.now()}`,
        template_name: req.body?.templateName || req.body?.template_name,
        description: req.body?.description || null,
        report_type: req.body?.reportType || req.body?.report_type || 'security',
        template_content: req.body?.templateContent || req.body?.template_content || {},
        parameters: req.body?.parameters || {},
        created_by: req.body?.createdBy || req.body?.created_by || null,
        created_at: new Date(),
        is_public: req.body?.isPublic !== false,
        updated_at: new Date()
      })
      .returning('*');

    res.status(201).json({ success: true, data: template, template });
  } catch (error) {
    logger.error('Failed to create report template:', error);
    res.status(503).json({ success: false, message: 'Failed to create report template' });
  }
});

module.exports = router;
