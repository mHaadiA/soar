const winston = require('winston');
const { getRequestId } = require('./requestContext');

const isProduction = process.env.NODE_ENV === 'production';

// Inject the per-request correlation id (when running inside a request context)
// into every log record.
const requestIdFormat = winston.format((info) => {
  const requestId = getRequestId();
  if (requestId) {
    info.requestId = requestId;
  }
  return info;
});

const baseFormat = winston.format.combine(
  requestIdFormat(),
  winston.format.timestamp({ format: 'YYYY-MM-DD HH:mm:ss' }),
  winston.format.errors({ stack: true }),
  winston.format.splat()
);

// Structured JSON in production (machine-parseable, ships to log aggregators);
// human-friendly colorized output in development.
const jsonFormat = winston.format.combine(baseFormat, winston.format.json());

const consoleFormat = winston.format.combine(
  baseFormat,
  winston.format.colorize(),
  winston.format.printf(({ timestamp, level, message, ...metadata }) => {
    let msg = `${timestamp} [${level}]: ${message}`;
    if (Object.keys(metadata).length > 0) {
      msg += ` ${JSON.stringify(metadata)}`;
    }
    return msg;
  })
);

const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  defaultMeta: { service: 'cybersoc-backend' },
  transports: [
    new winston.transports.Console({
      format: isProduction ? jsonFormat : consoleFormat
    })
  ]
});

module.exports = logger;
