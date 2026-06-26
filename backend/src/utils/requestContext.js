const { AsyncLocalStorage } = require('async_hooks');
const crypto = require('crypto');

// Per-request context propagated via AsyncLocalStorage so every log line emitted
// during a request automatically carries its correlation id without threading it
// through every function call.
const als = new AsyncLocalStorage();

function getStore() {
  return als.getStore();
}

function getRequestId() {
  const store = als.getStore();
  return store ? store.requestId : undefined;
}

// Express middleware: assign/propagate a request (correlation) id. Honours an
// inbound X-Request-Id (e.g. from a proxy) and echoes it back on the response.
function requestIdMiddleware(req, res, next) {
  const headerId = req.headers['x-request-id'];
  const requestId = (typeof headerId === 'string' && headerId.trim()) ? headerId.trim() : crypto.randomUUID();
  req.id = requestId;
  res.setHeader('X-Request-Id', requestId);
  als.run({ requestId }, () => next());
}

module.exports = { als, getStore, getRequestId, requestIdMiddleware };
