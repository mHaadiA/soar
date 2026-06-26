const { authorize } = require('./auth');

// Canonical role model. Reconciled with the seeded roles (analyst, responder) and
// the roles referenced across the docs/UI (admin, hunter, compliance, auditor).
const ROLES = Object.freeze({
  ADMIN: 'admin',          // full access incl. user/role/integration/license management
  ANALYST: 'analyst',      // SOC analyst — triage/investigate, manage alerts/incidents/assets
  HUNTER: 'hunter',        // threat hunter — create hunts/queries
  RESPONDER: 'responder',  // incident responder (IR) — drive incidents/forensics/containment
  COMPLIANCE: 'compliance',// GRC/compliance officer — manage frameworks/controls/assessments
  AUDITOR: 'auditor'       // read-only across the platform
});

// Every non-auditor role may perform routine create/update operations.
const OPERATORS = Object.freeze([
  ROLES.ADMIN,
  ROLES.ANALYST,
  ROLES.HUNTER,
  ROLES.RESPONDER,
  ROLES.COMPLIANCE
]);

const ADMIN_ONLY = Object.freeze([ROLES.ADMIN]);

const READ_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

// Wrap a resolver into Express middleware. `resolve(req)` returns the array of
// roles allowed for this request, or null/[] meaning "any authenticated user".
// Delegates the actual check to authorize() so behaviour (401/403) stays uniform.
function rbac(resolve) {
  return (req, res, next) => {
    const roles = typeof resolve === 'function' ? resolve(req) : resolve;
    return authorize(Array.isArray(roles) ? roles : [])(req, res, next);
  };
}

// Method-aware policy: reads are open to any authenticated role by default; writes
// (POST/PUT/PATCH) require `write`; deletes require `remove`. Pass `read` to also
// restrict reads (e.g. user management).
function policy({ read = null, write = OPERATORS, remove = ADMIN_ONLY } = {}) {
  return (req) => {
    if (READ_METHODS.has(req.method)) {
      return read;
    }
    if (req.method === 'DELETE') {
      return remove;
    }
    return write; // POST / PUT / PATCH
  };
}

// Integrations need finer rules than a single method map: creating/updating/
// removing a connector is an admin action, while running a connector action
// (test/sync/webhook/test-syslog — all POSTs to /:id/<action>) is an operator
// task. Reads stay open. NOTE: req.path here is mount-relative ("/", "/:id/test").
function integrationsPolicy(req) {
  if (READ_METHODS.has(req.method)) {
    return null; // any authenticated role
  }
  if (req.method === 'POST' && (req.path === '/' || req.path === '')) {
    return ADMIN_ONLY; // create a connector
  }
  if (req.method === 'POST') {
    return OPERATORS; // /:id/test, /:id/sync, /:id/webhook, /:id/test-syslog
  }
  return ADMIN_ONLY; // PUT, PATCH (status), DELETE
}

module.exports = { ROLES, OPERATORS, ADMIN_ONLY, rbac, policy, integrationsPolicy };
