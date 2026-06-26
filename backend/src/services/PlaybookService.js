const logger = require('../utils/logger');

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
}

module.exports = PlaybookService;
