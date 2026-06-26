const bcrypt = require('bcryptjs');

async function insertIfEmpty(knex, tableName, rows) {
  const [{ count }] = await knex(tableName).count({ count: '*' });
  if (Number(count) > 0 || rows.length === 0) {
    return;
  }

  await knex.batchInsert(tableName, rows, 50);
}

exports.up = async function up(knex) {
  await knex.schema.createTable('users', (table) => {
    table.text('id').primary();
    table.text('email').notNullable().unique();
    table.text('password_hash').notNullable();
    table.text('full_name');
    table.text('department');
    table.text('title');
    table.text('role').notNullable().defaultTo('analyst');
    table.text('status').notNullable().defaultTo('active');
    table.timestamp('last_login', { useTz: true });
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('roles', (table) => {
    table.text('id').primary();
    table.text('role_name').notNullable().unique();
    table.text('description');
    table.boolean('is_system_role').notNullable().defaultTo(false);
    table.jsonb('permissions').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('threat_events', (table) => {
    table.text('id').primary();
    table.text('external_id');
    table.text('integration_id');
    table.text('asset_id');
    table.timestamp('timestamp', { useTz: true }).notNullable();
    table.text('severity').notNullable();
    table.text('type').notNullable();
    table.text('source').notNullable();
    table.text('destination').notNullable();
    table.text('description').notNullable();
    table.text('status').notNullable();
    table.jsonb('indicators').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.integer('destination_port');
    table.text('user');
    table.bigInteger('bytes_out');
    table.jsonb('raw_data').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('assets', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('type').notNullable();
    table.text('ip').notNullable();
    table.text('status').notNullable();
    table.integer('risk_score').notNullable().defaultTo(0);
    table.timestamp('last_seen', { useTz: true }).notNullable();
    table.text('os');
    table.text('location');
    table.text('owner');
    table.text('criticality').notNullable().defaultTo('medium');
    table.integer('vulnerabilities').notNullable().defaultTo(0);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('honeypots', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('type').notNullable();
    table.text('status').notNullable();
    table.integer('interactions').notNullable().defaultTo(0);
    table.timestamp('last_activity', { useTz: true }).notNullable();
    table.jsonb('location').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.jsonb('attackers').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('techniques').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('threat_intelligence', (table) => {
    table.text('id').primary();
    table.text('external_id');
    table.text('integration_id');
    table.text('ioc').notNullable();
    table.text('type').notNullable();
    table.integer('confidence').notNullable().defaultTo(0);
    table.text('severity').notNullable();
    table.text('source').notNullable();
    table.timestamp('first_seen', { useTz: true }).notNullable();
    table.timestamp('last_seen', { useTz: true }).notNullable();
    table.jsonb('tags').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.text('campaign').notNullable();
    table.text('attribution').notNullable();
    table.jsonb('raw_data').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('integrations', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('type').notNullable();
    table.text('vendor').notNullable();
    table.text('status').notNullable().defaultTo('disconnected');
    table.timestamp('last_sync', { useTz: true });
    table.integer('events_received').notNullable().defaultTo(0);
    table.integer('health_score').notNullable().defaultTo(0);
    table.jsonb('config').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.integer('poll_interval').notNullable().defaultTo(60000);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('cloud_resources', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('type').notNullable();
    table.text('provider').notNullable();
    table.text('region').notNullable();
    table.text('status').notNullable();
    table.integer('security_score').notNullable().defaultTo(0);
    table.jsonb('compliance').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('tags').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('alerts', (table) => {
    table.text('id').primary();
    table.text('title').notNullable();
    table.text('severity').notNullable();
    table.text('status').notNullable();
    table.text('source').notNullable();
    table.timestamp('created_at', { useTz: true }).notNullable();
    table.text('description').notNullable();
  });

  await knex.schema.createTable('forensic_cases', (table) => {
    table.text('id').primary();
    table.text('case_number').notNullable();
    table.text('title').notNullable();
    table.text('description').notNullable();
    table.text('case_type').notNullable();
    table.text('severity').notNullable();
    table.text('status').notNullable();
    table.text('assigned_to').notNullable();
    table.timestamp('opened_at', { useTz: true }).notNullable();
    table.integer('evidence_count').notNullable().defaultTo(0);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('detection_rules', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('description');
    table.text('status').notNullable().defaultTo('active');
    table.jsonb('conditions').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.jsonb('actions').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('correlated_alerts', (table) => {
    table.text('id').primary();
    table.text('type').notNullable();
    table.text('severity').notNullable();
    table.text('source').notNullable();
    table.text('description').notNullable();
    table.jsonb('events').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.float('confidence').notNullable().defaultTo(0);
    table.text('status').notNullable().defaultTo('active');
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('playbooks', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('description');
    table.text('trigger_type').notNullable();
    table.text('trigger_conditions').notNullable().defaultTo('');
    table.text('status').notNullable().defaultTo('active');
    table.jsonb('steps').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('playbook_executions', (table) => {
    table.text('id').primary();
    table.text('playbook_id').notNullable();
    table.text('trigger_event_id');
    table.text('trigger_alert_id');
    table.text('status').notNullable().defaultTo('running');
    table.integer('progress').notNullable().defaultTo(0);
    table.timestamp('started_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('completed_at', { useTz: true });
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('audit_log', (table) => {
    table.text('id').primary();
    table.text('resource_type').notNullable();
    table.text('resource_id').notNullable();
    table.text('action').notNullable();
    table.jsonb('details').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  const now = new Date();
  const initialAdminPassword = process.env.INITIAL_ADMIN_PASSWORD;
  if (!initialAdminPassword) {
    throw new Error('INITIAL_ADMIN_PASSWORD is required to seed the initial admin user');
  }

  const passwordHash = bcrypt.hashSync(initialAdminPassword, 12);

  await insertIfEmpty(knex, 'roles', [
    { id: 'role-admin', role_name: 'Administrator', description: 'Full system access', is_system_role: true, permissions: JSON.stringify(['*']) },
    { id: 'role-analyst', role_name: 'Security Analyst', description: 'Security operations and analysis', is_system_role: true, permissions: JSON.stringify(['dashboard', 'threat-intel', 'assets', 'reports']) },
    { id: 'role-responder', role_name: 'Incident Responder', description: 'Incident response and forensics', is_system_role: true, permissions: JSON.stringify(['dashboard', 'forensics', 'reports']) },
    { id: 'role-hunter', role_name: 'Threat Hunter', description: 'Proactive threat hunting', is_system_role: true, permissions: JSON.stringify(['threat-hunting', 'threat-intel', 'reports']) }
  ]);

  await insertIfEmpty(knex, 'users', [
    { id: 'user-admin', email: 'admin@cybersoc.local', password_hash: passwordHash, full_name: 'CyberSOC Admin', department: 'Security', title: 'Security Director', role: 'admin', status: 'active', last_login: now },
    { id: 'user-analyst', email: 'analyst@cybersoc.local', password_hash: passwordHash, full_name: 'Sarah Analyst', department: 'SOC', title: 'Security Analyst', role: 'analyst', status: 'active', last_login: now },
    { id: 'user-hunter', email: 'hunter@cybersoc.local', password_hash: passwordHash, full_name: 'Mike Hunter', department: 'Threat Intel', title: 'Threat Hunter', role: 'hunter', status: 'active', last_login: now }
  ]);

};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('forensic_cases');
  await knex.schema.dropTableIfExists('audit_log');
  await knex.schema.dropTableIfExists('playbook_executions');
  await knex.schema.dropTableIfExists('playbooks');
  await knex.schema.dropTableIfExists('correlated_alerts');
  await knex.schema.dropTableIfExists('detection_rules');
  await knex.schema.dropTableIfExists('alerts');
  await knex.schema.dropTableIfExists('cloud_resources');
  await knex.schema.dropTableIfExists('integrations');
  await knex.schema.dropTableIfExists('threat_intelligence');
  await knex.schema.dropTableIfExists('honeypots');
  await knex.schema.dropTableIfExists('assets');
  await knex.schema.dropTableIfExists('threat_events');
  await knex.schema.dropTableIfExists('roles');
  await knex.schema.dropTableIfExists('users');
};
