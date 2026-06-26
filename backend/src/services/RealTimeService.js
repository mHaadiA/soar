const logger = require('../utils/logger');

class RealTimeService {
  constructor(io) {
    this.io = io;
    this.running = false;
  }

  start() {
    if (this.running) return;
    this.running = true;
    logger.info('RealTimeService started');
  }

  stop() {
    this.running = false;
    logger.info('RealTimeService stopped');
  }

  emit(event, data) {
    if (this.io) {
      this.io.emit(event, data);
    }
  }
}

module.exports = RealTimeService;
