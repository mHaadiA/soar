// Idempotent development seed for CyberSOC.
//
// Loads a small, stable set of sample data so a freshly-migrated database has
// something to render in the UI. Safe to run repeatedly: every row uses a fixed
// text id with onConflict('id').ignore(), so re-running never duplicates rows or
// overwrites edits. This is DEV/demo data only — do not run it against production.
//
// Usage:  cd backend && npm run migrate && npm run seed
//
// Schema reference: backend/src/migrations/20260505000000_create_production_schema.js
// (roles / assets / alerts are all single-tenant, text primary keys, no enums).

const now = new Date();

const roles = [
  {
    id: 'role-analyst',
    role_name: 'analyst',
    description: 'SOC analyst — triage alerts and investigate incidents',
    is_system_role: true,
    permissions: JSON.stringify(['alerts', 'incidents', 'threat-hunting', 'assets'])
  },
  {
    id: 'role-responder',
    role_name: 'responder',
    description: 'Incident responder — drive containment and response',
    is_system_role: true,
    permissions: JSON.stringify(['incidents', 'forensics', 'zero-trust'])
  }
];

const assets = [
  {
    id: 'seed-asset-dc01',
    name: 'DC01',
    type: 'server',
    ip: '10.0.0.10',
    status: 'online',
    risk_score: 42,
    last_seen: now, // NOT NULL with no DB default — must be supplied
    os: 'Windows Server 2022',
    location: 'HQ / Datacenter',
    owner: 'IT Infrastructure',
    criticality: 'critical',
    vulnerabilities: 3
  },
  {
    id: 'seed-asset-web01',
    name: 'web01',
    type: 'server',
    ip: '10.0.1.20',
    status: 'online',
    risk_score: 18,
    last_seen: now,
    os: 'Ubuntu 22.04 LTS',
    location: 'AWS / eu-west-1',
    owner: 'Platform Team',
    criticality: 'high',
    vulnerabilities: 1
  },
  {
    id: 'seed-asset-lap-014',
    name: 'LAP-014',
    type: 'endpoint',
    ip: '10.0.5.114',
    status: 'offline',
    risk_score: 7,
    last_seen: now,
    os: 'macOS 14',
    location: 'Remote',
    owner: 'j.doe',
    criticality: 'medium',
    vulnerabilities: 0
  }
];

const alerts = [
  {
    id: 'seed-alert-bruteforce',
    title: 'Multiple failed SSH logins on web01',
    severity: 'high',
    status: 'open',
    source: 'wazuh',
    created_at: now, // NOT NULL with no DB default — must be supplied
    description: 'Detected 24 failed SSH authentication attempts from 203.0.113.7 within 2 minutes.'
  },
  {
    id: 'seed-alert-edr-quarantine',
    title: 'EDR quarantined suspicious binary on LAP-014',
    severity: 'medium',
    status: 'investigating',
    source: 'edr',
    created_at: now,
    description: 'Endpoint agent quarantined an unsigned executable flagged by reputation lookup.'
  },
  {
    id: 'seed-alert-dc-priv',
    title: 'Privilege escalation attempt on DC01',
    severity: 'critical',
    status: 'open',
    source: 'wazuh',
    created_at: now,
    description: 'Unusual addition to the Domain Admins group detected outside the change window.'
  }
];

exports.seed = async function seed(knex) {
  await knex('roles').insert(roles).onConflict('id').ignore();
  await knex('assets').insert(assets).onConflict('id').ignore();
  await knex('alerts').insert(alerts).onConflict('id').ignore();
};
