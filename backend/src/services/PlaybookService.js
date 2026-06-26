const logger = require('../utils/logger');
const db = require('../config/database');
const { recordPlaybookExecution } = require('../observability/metrics');

class PlaybookService {
  constructor(io) {
    this.io = io;
    this.running = false;
  }

  start() {
    if (this.running) return;
    this.running = true;
    logger.info('PlaybookService started');
  }

  stop() {
    this.running = false;
    logger.info('PlaybookService stopped');
  }

  // TODO(Phase 1): real playbook engine — load the playbook definition, run its
  // steps (with branching/approvals/integrations), stream progress, and emit
  // `playbook_completed`. Until that exists this is a guarded no-op so the
  // critical-alert automation path (ThreatDetectionService / IntegrationService)
  // cannot throw and crash the correlation/integration loops.
  async executePlaybook(execution) {
    const executionId = execution && execution.id;

    logger.warn(
      'PlaybookService.executePlaybook: playbook execution is not yet implemented; ' +
        `marking execution ${executionId || '(unknown)'} as skipped (no steps will run).`
    );
    recordPlaybookExecution('skipped');

    // No persisted execution row to update (e.g. a bare object from a unit test) —
    // return a skipped result without touching the database.
    if (!executionId) {
      return { ...(execution || {}), status: 'skipped' };
    }

    try {
      const [updated] = await db('playbook_executions')
        .where({ id: executionId })
        .update({
          status: 'skipped',
          completed_at: new Date(),
          updated_at: new Date()
        })
        .returning('*');

      const result = updated || { ...execution, status: 'skipped' };

      if (this.io) {
        this.io.emit('playbook_skipped', result);
      }

      return result;
    } catch (error) {
      // Never let the automation path throw: log and degrade gracefully.
      logger.error('PlaybookService.executePlaybook failed to record skipped execution:', error);
      return { ...execution, status: 'skipped' };
    }
  }
}

module.exports = PlaybookService;
