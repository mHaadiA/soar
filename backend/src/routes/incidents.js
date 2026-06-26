const express = require('express');
const { body, validationResult } = require('express-validator');
const db = require('../config/database');
const logger = require('../utils/logger');

function normalizeArray(value) {
  if (Array.isArray(value)) {
    return value.filter((item) => typeof item === 'string' && item.trim()).map((item) => item.trim());
  }

  if (typeof value === 'string') {
    return value
      .split(/[\n,]/)
      .map((item) => item.trim())
      .filter(Boolean);
  }

  return [];
}

function normalizeObject(value) {
  if (value && typeof value === 'object' && !Array.isArray(value)) {
    return value;
  }

  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch (error) {
      throw new Error('Context must be valid JSON');
    }
  }

  return {};
}

function parseJsonField(value, fallback = {}) {
  if (value == null || value === '') {
    return fallback;
  }

  if (typeof value === 'object') {
    return value;
  }

  if (typeof value === 'string') {
    try {
      return JSON.parse(value);
    } catch (error) {
      throw new Error('Value must be valid JSON');
    }
  }

  return fallback;
}

function normalizeNotes(value) {
  const parsed = parseJsonField(value, []);
  if (!Array.isArray(parsed)) {
    return [];
  }

  return parsed
    .map((note) => {
      if (!note || typeof note !== 'object' || Array.isArray(note)) {
        return null;
      }

      const entry = note;
      return {
        id: typeof entry.id === 'string' && entry.id.trim() ? entry.id : `note-${Date.now()}-${Math.random().toString(16).slice(2, 8)}`,
        body: typeof entry.body === 'string' ? entry.body : '',
        author: typeof entry.author === 'string' && entry.author.trim() ? entry.author : 'SOC',
        created_at: typeof entry.created_at === 'string' || typeof entry.created_at === 'number' ? new Date(entry.created_at).toISOString() : new Date().toISOString()
      };
    })
    .filter((note) => Boolean(note && note.body));
}

function normalizeStatusHistory(value) {
  const parsed = parseJsonField(value, []);
  if (!Array.isArray(parsed)) {
    return [];
  }

  return parsed
    .map((entry) => {
      if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
        return null;
      }

      const item = entry;
      const status = typeof item.status === 'string' ? item.status : '';
      const label = typeof item.label === 'string' && item.label.trim() ? item.label : status;
      if (!status) {
        return null;
      }

      return {
        id: typeof item.id === 'string' && item.id.trim() ? item.id : `status-${Date.now()}-${Math.random().toString(16).slice(2, 8)}`,
        status,
        label,
        timestamp: typeof item.timestamp === 'string' || typeof item.timestamp === 'number' ? new Date(item.timestamp).toISOString() : new Date().toISOString(),
        actor: typeof item.actor === 'string' && item.actor.trim() ? item.actor : 'SOC',
        note: typeof item.note === 'string' ? item.note : ''
      };
    })
    .filter(Boolean);
}

function appendStatusHistory(existing, status, actor = 'SOC', note = '') {
  const history = normalizeStatusHistory(existing);
  history.push({
    id: `status-${Date.now()}-${Math.random().toString(16).slice(2, 8)}`,
    status,
    label: status,
    timestamp: new Date().toISOString(),
    actor,
    note
  });
  return history;
}

// jsonb columns must be serialized before insert/update: node-postgres encodes
// raw JS arrays as Postgres array literals ("{...}"), which are invalid JSON for a
// jsonb column. Stringify the known jsonb fields (objects are auto-encoded by pg,
// but we normalize all of them for consistency with the other routes).
const JSONB_FIELDS = ['tags', 'context', 'notes', 'status_history'];

function serializeJsonb(payload) {
  const out = { ...payload };
  for (const key of JSONB_FIELDS) {
    if (out[key] !== undefined && out[key] !== null && typeof out[key] !== 'string') {
      out[key] = JSON.stringify(out[key]);
    }
  }
  return out;
}

function buildIncidentUpdate(body = {}) {
  const update = {
    title: body.title,
    description: body.description,
    severity: body.severity,
    status: body.status,
    source_type: body.source_type || body.sourceType,
    source_id: body.source_id || body.sourceId || null,
    owner: body.owner || null,
    assigned_to: body.assigned_to || body.assignedTo || null,
    tags: body.tags !== undefined ? normalizeArray(body.tags) : undefined,
    context: body.context !== undefined ? normalizeObject(body.context) : undefined,
    resolution_summary: body.resolution_summary || body.resolutionSummary || null,
    due_at: body.due_at || body.dueAt || null,
    updated_at: new Date()
  };

  if (update.status === 'resolved') {
    update.closed_at = new Date();
  } else if (update.status) {
    update.closed_at = null;
  }

  Object.keys(update).forEach((key) => {
    if (update[key] === undefined) {
      delete update[key];
    }
  });

  return update;
}

const router = express.Router();

router.get('/', async (_req, res) => {
  try {
    const incidents = await db('incidents').select('*').orderBy('created_at', 'desc');
    res.json({ success: true, data: incidents, incidents, source: 'database' });
  } catch (error) {
    logger.error('Failed to fetch incidents:', error);
    res.status(503).json({ success: false, message: 'Incidents unavailable' });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const incident = await db('incidents').where('id', req.params.id).first();

    if (!incident) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    res.json({ success: true, data: incident, incident, source: 'database' });
  } catch (error) {
    logger.error('Failed to fetch incident:', error);
    res.status(500).json({ success: false, message: 'Failed to fetch incident' });
  }
});

router.post('/', [
  body('title').notEmpty().withMessage('Title is required'),
  body('description').notEmpty().withMessage('Description is required'),
  body('severity').optional().isIn(['critical', 'high', 'medium', 'low']).withMessage('Invalid severity'),
  body('status').optional().isIn(['open', 'investigating', 'contained', 'resolved']).withMessage('Invalid status')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ success: false, message: 'Validation failed', errors: errors.array() });
    }

    const now = new Date();
    const incidentNumber = req.body.incident_number || `INC-${now.getFullYear()}-${String(now.getTime()).slice(-6)}`;
    const [incident] = await db('incidents')
      .insert(serializeJsonb({
        id: req.body.id || `incident-${Date.now()}`,
        incident_number: incidentNumber,
        title: req.body.title,
        description: req.body.description,
        severity: req.body.severity || 'medium',
        status: req.body.status || 'open',
        source_type: req.body.source_type || req.body.sourceType || 'manual',
        source_id: req.body.source_id || req.body.sourceId || null,
        owner: req.body.owner || null,
        assigned_to: req.body.assigned_to || req.body.assignedTo || null,
        tags: normalizeArray(req.body.tags),
        context: normalizeObject(req.body.context),
        resolution_summary: req.body.resolution_summary || req.body.resolutionSummary || null,
        due_at: req.body.due_at || req.body.dueAt || null,
        notes: normalizeNotes(req.body.notes),
        status_history: normalizeStatusHistory(req.body.status_history).length > 0 ? normalizeStatusHistory(req.body.status_history) : [{
          id: `status-${Date.now()}-${Math.random().toString(16).slice(2, 8)}`,
          status: req.body.status || 'open',
          label: req.body.status || 'open',
          timestamp: now.toISOString(),
          actor: req.body.owner || 'SOC',
          note: 'Incident created'
        }],
        created_at: now,
        updated_at: now,
        closed_at: req.body.status === 'resolved' ? now : null
      }))
      .returning('*');

    res.status(201).json({ success: true, data: incident, incident, message: 'Incident created successfully' });
  } catch (error) {
    logger.error('Failed to create incident:', error);
    res.status(500).json({ success: false, message: 'Failed to create incident' });
  }
});

router.patch('/:id', async (req, res) => {
  try {
    const update = buildIncidentUpdate(req.body);

    if (update.context) {
      update.context = normalizeObject(update.context);
    }

    if (update.tags !== undefined) {
      update.tags = normalizeArray(update.tags);
    }

    if (update.notes !== undefined) {
      update.notes = normalizeNotes(update.notes);
    }

    if (update.status) {
      const existing = await db('incidents').where('id', req.params.id).first();
      if (existing) {
        update.status_history = appendStatusHistory(
          existing.status_history,
          update.status,
          req.body.assigned_to || req.body.assignedTo || req.body.owner || 'SOC',
          req.body.resolution_summary || req.body.resolutionSummary || ''
        );
      }
    }

    const [incident] = await db('incidents')
      .where('id', req.params.id)
      .update(serializeJsonb(update))
      .returning('*');

    if (!incident) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    res.json({ success: true, data: incident, incident, message: 'Incident updated successfully' });
  } catch (error) {
    logger.error('Failed to update incident:', error);
    res.status(500).json({ success: false, message: 'Failed to update incident' });
  }
});

router.patch('/:id/status', [
  body('status').isIn(['open', 'investigating', 'contained', 'resolved']).withMessage('Invalid status')
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ success: false, message: 'Validation failed', errors: errors.array() });
    }

    const existing = await db('incidents').where('id', req.params.id).first();
    if (!existing) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    const [incident] = await db('incidents')
      .where('id', req.params.id)
      .update(serializeJsonb({
        status: req.body.status,
        closed_at: req.body.status === 'resolved' ? new Date() : null,
        updated_at: new Date(),
        status_history: appendStatusHistory(existing.status_history, req.body.status, req.body.actor || existing.assigned_to || existing.owner || 'SOC', req.body.note || '')
      }))
      .returning('*');

    res.json({ success: true, data: incident, incident, message: 'Incident status updated successfully' });
  } catch (error) {
    logger.error('Failed to update incident status:', error);
    res.status(500).json({ success: false, message: 'Failed to update incident status' });
  }
});

router.post('/:id/notes', [
  body('body').notEmpty().withMessage('Note body is required'),
  body('author').optional().isString()
], async (req, res) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ success: false, message: 'Validation failed', errors: errors.array() });
    }

    const incident = await db('incidents').where('id', req.params.id).first();
    if (!incident) {
      return res.status(404).json({ success: false, message: 'Incident not found' });
    }

    const notes = normalizeNotes(incident.notes);
    const note = {
      id: `note-${Date.now()}-${Math.random().toString(16).slice(2, 8)}`,
      body: req.body.body,
      author: req.body.author || 'SOC',
      created_at: new Date().toISOString()
    };

    notes.unshift(note);

    const [updated] = await db('incidents')
      .where('id', req.params.id)
      .update(serializeJsonb({
        notes,
        status_history: appendStatusHistory(incident.status_history, incident.status, req.body.author || incident.assigned_to || incident.owner || 'SOC', 'Note added'),
        updated_at: new Date()
      }))
      .returning('*');

    res.status(201).json({ success: true, data: updated, incident: updated, note, message: 'Incident note added successfully' });
  } catch (error) {
    logger.error('Failed to add incident note:', error);
    res.status(500).json({ success: false, message: 'Failed to add incident note' });
  }
});

module.exports = router;
