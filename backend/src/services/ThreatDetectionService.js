const logger = require('../utils/logger');
const db = require('../config/database');
const redis = require('../config/redis');
const { recordCorrelatedAlert } = require('../observability/metrics');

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
      logger.warn('Failed to parse detection JSON field, using fallback', { error: error.message });
      return fallback;
    }
  }

  return fallback;
}

class ThreatDetectionService {
  constructor(io) {
    this.io = io;
    this.rules = new Map();
    this.heuristics = new Map();
    this.correlationEngine = null;
  }

  async start() {
    logger.info('Starting Threat Detection Service');
    await this.loadDetectionRules();
    await this.initializeHeuristics();
    this.startCorrelationEngine();
  }

  async loadDetectionRules() {
    try {
      const rules = await db('detection_rules').where('status', 'active');
      
      for (const rule of rules) {
        this.rules.set(rule.id, {
          ...rule,
          conditions: parseJsonField(rule.conditions),
          actions: parseJsonField(rule.actions)
        });
      }
      
      logger.info(`Loaded ${rules.length} detection rules`);
    } catch (error) {
      logger.error('Failed to load detection rules:', error);
    }
  }

  async initializeHeuristics() {
    // Statistical anomaly-detection heuristics (NOT machine learning). Each entry
    // is a simple variance-threshold config over a fixed feature set; scoring is
    // plain statistics in calculateHeuristicAnomalyScore() — there is no model
    // training or inference here.
    // TODO(Phase 5): real UEBA/ML (model training + inference) replaces this.
    this.heuristics.set('network_anomaly', {
      type: 'variance_threshold',
      threshold: 0.1,
      features: ['packet_count', 'byte_count', 'connection_duration']
    });

    this.heuristics.set('user_behavior', {
      type: 'variance_threshold',
      threshold: 0.05,
      features: ['login_time', 'access_patterns', 'data_volume']
    });

    logger.info('Anomaly-detection heuristics initialized');
  }

  startCorrelationEngine() {
    // Process events every 10 seconds
    this.correlationEngine = setInterval(async () => {
      await this.correlateEvents();
    }, 10000);
  }

  async correlateEvents() {
    try {
      // Get recent events (last 5 minutes)
      const recentEvents = await db('threat_events')
        .where('created_at', '>', new Date(Date.now() - 5 * 60 * 1000))
        .orderBy('created_at', 'desc');

      // Group events by source IP
      const eventsBySource = this.groupEventsBySource(recentEvents);
      
      // Detect patterns
      for (const [sourceIp, events] of eventsBySource) {
        await this.detectAttackPatterns(sourceIp, events);
      }

      // Detect lateral movement
      await this.detectLateralMovement(recentEvents);
      
      // Detect data exfiltration
      await this.detectDataExfiltration(recentEvents);

    } catch (error) {
      logger.error('Correlation engine error:', error);
    }
  }

  groupEventsBySource(events) {
    const grouped = new Map();
    
    for (const event of events) {
      if (!grouped.has(event.source)) {
        grouped.set(event.source, []);
      }
      grouped.get(event.source).push(event);
    }
    
    return grouped;
  }

  async detectAttackPatterns(sourceIp, events) {
    // Brute force detection
    if (events.length >= 10) {
      const loginAttempts = events.filter(e => 
        e.type.toLowerCase().includes('login') || 
        e.type.toLowerCase().includes('auth')
      );
      
      if (loginAttempts.length >= 5) {
        await this.createCorrelatedAlert({
          type: 'Brute Force Attack',
          severity: 'high',
          source: sourceIp,
          description: `Detected ${loginAttempts.length} login attempts from ${sourceIp}`,
          events: loginAttempts.map(e => e.id),
          confidence: 0.9
        });
      }
    }

    // Port scanning detection
    const uniquePorts = new Set(events.map(e => e.destination_port).filter(Boolean));
    if (uniquePorts.size >= 20) {
      await this.createCorrelatedAlert({
        type: 'Port Scanning',
        severity: 'medium',
        source: sourceIp,
        description: `Detected scanning of ${uniquePorts.size} ports from ${sourceIp}`,
        events: events.map(e => e.id),
        confidence: 0.8
      });
    }
  }

  async detectLateralMovement(events) {
    // Look for authentication events across multiple hosts
    const authEvents = events.filter(e => 
      e.type.toLowerCase().includes('login') || 
      e.type.toLowerCase().includes('auth')
    );

    const userMovement = new Map();
    
    for (const event of authEvents) {
      const user = event.user || 'unknown';
      if (!userMovement.has(user)) {
        userMovement.set(user, new Set());
      }
      userMovement.get(user).add(event.destination);
    }

    for (const [user, hosts] of userMovement) {
      if (hosts.size >= 5) {
        await this.createCorrelatedAlert({
          type: 'Lateral Movement',
          severity: 'critical',
          source: user,
          description: `User ${user} authenticated to ${hosts.size} different hosts`,
          events: authEvents.filter(e => e.user === user).map(e => e.id),
          confidence: 0.85
        });
      }
    }
  }

  async detectDataExfiltration(events) {
    // Look for large data transfers
    const dataEvents = events.filter(e => 
      e.bytes_out && parseInt(e.bytes_out) > 100 * 1024 * 1024 // > 100MB
    );

    if (dataEvents.length >= 3) {
      const totalBytes = dataEvents.reduce((sum, e) => sum + parseInt(e.bytes_out), 0);
      
      await this.createCorrelatedAlert({
        type: 'Data Exfiltration',
        severity: 'critical',
        source: 'Multiple',
        description: `Detected ${this.formatBytes(totalBytes)} of data transfer`,
        events: dataEvents.map(e => e.id),
        confidence: 0.75
      });
    }
  }

  async createCorrelatedAlert(alertData) {
    const alert = {
      ...alertData,
      status: 'active',
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedAlert] = await db('correlated_alerts').insert(alert).returning('*');
    recordCorrelatedAlert(insertedAlert.type, insertedAlert.severity);

    // Emit real-time alert
    this.io.emit('correlated_alert', insertedAlert);
    
    // Trigger automated response for critical alerts
    if (alert.severity === 'critical') {
      await this.triggerAutomatedResponse(insertedAlert);
    }

    logger.info(`Created correlated alert: ${insertedAlert.type} - ${insertedAlert.id}`);
  }

  async triggerAutomatedResponse(alert) {
    // Find applicable playbooks
    const playbooks = await db('playbooks')
      .where('trigger_type', 'alert')
      .where('trigger_conditions', 'like', `%${alert.type}%`)
      .where('status', 'active');

    for (const playbook of playbooks) {
      await this.executePlaybook(playbook.id, alert);
    }
  }

  async executePlaybook(playbookId, triggerAlert) {
    const execution = {
      playbook_id: playbookId,
      trigger_alert_id: triggerAlert.id,
      status: 'running',
      progress: 0,
      started_at: new Date(),
      created_at: new Date(),
      updated_at: new Date()
    };

    const [insertedExecution] = await db('playbook_executions').insert(execution).returning('*');
    
    this.io.emit('playbook_started', insertedExecution);
    
    // Queue playbook execution
    const PlaybookService = require('./PlaybookService');
    const playbookService = new PlaybookService(this.io);
    await playbookService.executePlaybook(insertedExecution);
  }

  async analyzeWithHeuristics(eventData, heuristicType) {
    const heuristic = this.heuristics.get(heuristicType);
    if (!heuristic) {
      return { anomaly: false, score: 0 };
    }

    // Simple statistical heuristic (variance-based), NOT an ML model.
    const features = this.extractFeatures(eventData, heuristic.features);
    const score = this.calculateHeuristicAnomalyScore(features);

    return {
      anomaly: score > heuristic.threshold,
      score: score,
      confidence: Math.min(score * 2, 1.0)
    };
  }

  extractFeatures(eventData, featureList) {
    const features = {};
    
    for (const feature of featureList) {
      switch (feature) {
        case 'packet_count':
          features[feature] = eventData.packet_count || 0;
          break;
        case 'byte_count':
          features[feature] = eventData.bytes_out || 0;
          break;
        case 'connection_duration':
          features[feature] = eventData.duration || 0;
          break;
        case 'login_time':
          const hour = new Date(eventData.timestamp).getHours();
          features[feature] = hour;
          break;
        default:
          features[feature] = 0;
      }
    }
    
    return features;
  }

  calculateHeuristicAnomalyScore(features) {
    // Simple statistical anomaly heuristic: scaled variance of the feature
    // values, clamped to [0,1]. This is NOT an ML model — see initializeHeuristics().
    const values = Object.values(features);
    const mean = values.reduce((a, b) => a + b, 0) / values.length;
    const variance = values.reduce((a, b) => a + Math.pow(b - mean, 2), 0) / values.length;

    return Math.min(variance / 1000, 1.0);
  }

  async addDetectionRule(ruleData) {
    const [rule] = await db('detection_rules').insert({
      ...ruleData,
      created_at: new Date(),
      updated_at: new Date()
    }).returning('*');

    this.rules.set(rule.id, {
      ...rule,
      conditions: parseJsonField(rule.conditions),
      actions: parseJsonField(rule.actions)
    });

    return rule;
  }

  async updateDetectionRule(ruleId, ruleData) {
    const [rule] = await db('detection_rules')
      .where('id', ruleId)
      .update({
        ...ruleData,
        updated_at: new Date()
      })
      .returning('*');

    this.rules.set(rule.id, {
      ...rule,
      conditions: parseJsonField(rule.conditions),
      actions: parseJsonField(rule.actions)
    });

    return rule;
  }

  async deleteDetectionRule(ruleId) {
    await db('detection_rules').where('id', ruleId).del();
    this.rules.delete(ruleId);
  }

  formatBytes(bytes) {
    if (bytes === 0) return '0 Bytes';
    const k = 1024;
    const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB'];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
  }

  stop() {
    if (this.correlationEngine) {
      clearInterval(this.correlationEngine);
    }
    logger.info('Threat Detection Service stopped');
  }
}

module.exports = ThreatDetectionService;
