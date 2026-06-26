const winston = require('winston');

function safeMetadata(value, seen = new WeakSet(), depth = 0) {
  if (value == null || typeof value === 'string' || typeof value === 'number' || typeof value === 'boolean') {
    return value;
  }
  if (typeof value === 'bigint') return value.toString();
  if (typeof value === 'function') return `[Function ${value.name || 'anonymous'}]`;
  if (value instanceof Error) {
    return {
      name: value.name,
      message: value.message,
      code: value.code,
      status: value.status || value.statusCode,
      stack: value.stack
    };
  }
  if (typeof value !== 'object') return String(value);
  if (seen.has(value)) return '[Circular]';
  if (depth >= 4) return `[${value.constructor?.name || 'Object'}]`;

  seen.add(value);
  if (Array.isArray(value)) {
    return value.slice(0, 25).map((item) => safeMetadata(item, seen, depth + 1));
  }

  const output = {};
  for (const key of Object.keys(value).slice(0, 40)) {
    const lower = key.toLowerCase();
    if (/(password|token|secret|authorization|cookie|apikey|api_key)/.test(lower)) {
      output[key] = '[REDACTED]';
      continue;
    }
    if (['req', 'res', 'request', 'socket', 'client', 'connection', '_httpmessage'].includes(lower)) {
      output[key] = `[${value[key]?.constructor?.name || 'Object'}]`;
      continue;
    }
    output[key] = safeMetadata(value[key], seen, depth + 1);
  }
  seen.delete(value);
  return output;
}

function stringifyMetadata(metadata) {
  try {
    const keys = Object.keys(metadata || {});
    const numericKeys = keys.filter((key) => /^\d+$/.test(key));
    if (numericKeys.length && numericKeys.length >= keys.length - 2) {
      const splatMessage = numericKeys
        .sort((a, b) => Number(a) - Number(b))
        .map((key) => metadata[key])
        .join('');
      const rest = Object.fromEntries(keys.filter((key) => !/^\d+$/.test(key)).map((key) => [key, metadata[key]]));
      return JSON.stringify(safeMetadata({ detail: splatMessage, ...rest }));
    }
    return JSON.stringify(safeMetadata(metadata));
  } catch (error) {
    return JSON.stringify({ serialization_error: error.message });
  }
}

const logFormat = winston.format.combine(
  winston.format.timestamp({ format: 'YYYY-MM-DD HH:mm:ss' }),
  winston.format.errors({ stack: true }),
  winston.format.splat(),
  winston.format.json()
);

const consoleFormat = winston.format.combine(
  winston.format.colorize(),
  winston.format.timestamp({ format: 'YYYY-MM-DD HH:mm:ss' }),
  winston.format.printf(({ timestamp, level, message, ...metadata }) => {
    let msg = `${timestamp} [${level}]: ${message}`;
    if (Object.keys(metadata).length > 0) {
      msg += ` ${stringifyMetadata(metadata)}`;
    }
    return msg;
  })
);

const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  format: logFormat,
  defaultMeta: { service: 'cybersoc-backend' },
  transports: [
    new winston.transports.Console({
      format: consoleFormat
    })
  ]
});

module.exports = logger;
