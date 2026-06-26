exports.up = async function up(knex) {
  await knex.schema.createTable('compliance_frameworks', (table) => {
    table.text('id').primary();
    table.text('framework_name').notNullable();
    table.text('framework_code').notNullable().unique();
    table.text('version');
    table.text('description');
    table.text('authority');
    table.text('category').notNullable().defaultTo('industry');
    table.boolean('enabled').notNullable().defaultTo(true);
    table.integer('controls_count').notNullable().defaultTo(0);
    table.timestamp('last_assessment', { useTz: true });
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('compliance_assessments', (table) => {
    table.text('id').primary();
    table.text('framework_id').notNullable().references('id').inTable('compliance_frameworks').onDelete('CASCADE');
    table.text('control_name').notNullable();
    table.text('status').notNullable().defaultTo('partial');
    table.timestamp('assessment_date', { useTz: true }).notNullable();
    table.text('assessor_id');
    table.integer('score');
    table.text('findings');
    table.text('remediation_plan');
    table.timestamp('next_assessment_date', { useTz: true });
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('zero_trust_policies', (table) => {
    table.text('id').primary();
    table.text('name').notNullable();
    table.text('description');
    table.text('policy_type').notNullable();
    table.jsonb('conditions').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.jsonb('actions').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.integer('trust_score_threshold').notNullable().defaultTo(0);
    table.boolean('enabled').notNullable().defaultTo(true);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('zero_trust_devices', (table) => {
    table.text('id').primary();
    table.text('device_id').notNullable().unique();
    table.text('user_id').notNullable();
    table.text('device_name');
    table.text('device_type').notNullable();
    table.text('os');
    table.integer('trust_score').notNullable().defaultTo(0);
    table.timestamp('last_verification', { useTz: true });
    table.timestamp('registered_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.text('status').notNullable().defaultTo('active');
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('executive_metrics', (table) => {
    table.text('id').primary();
    table.text('metric_name').notNullable();
    table.text('metric_type').notNullable();
    table.decimal('value', 18, 2).notNullable().defaultTo(0);
    table.decimal('target_value', 18, 2);
    table.text('unit');
    table.text('trend').notNullable().defaultTo('stable');
    table.timestamp('period_start', { useTz: true }).notNullable();
    table.timestamp('period_end', { useTz: true }).notNullable();
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('threat_hunts', (table) => {
    table.text('id').primary();
    table.text('hunt_name').notNullable();
    table.text('description');
    table.text('hypothesis').notNullable();
    table.text('status').notNullable().defaultTo('planning');
    table.text('priority').notNullable().defaultTo('medium');
    table.timestamp('started_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('completed_at', { useTz: true });
    table.text('hunter_id');
    table.integer('findings_count').notNullable().defaultTo(0);
    table.integer('queries_executed').notNullable().defaultTo(0);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('hunting_queries', (table) => {
    table.text('id').primary();
    table.text('query_name').notNullable();
    table.text('description');
    table.text('query_text').notNullable();
    table.text('query_type').notNullable();
    table.jsonb('mitre_tactics').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('mitre_techniques').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('data_sources').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('tags').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.text('false_positive_rate');
    table.text('created_by');
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('last_executed', { useTz: true });
    table.integer('execution_count').notNullable().defaultTo(0);
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('generated_reports', (table) => {
    table.text('id').primary();
    table.text('template_id');
    table.text('report_name').notNullable();
    table.jsonb('report_data').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.text('file_path');
    table.text('file_format').notNullable().defaultTo('pdf');
    table.text('generated_by');
    table.timestamp('generated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.jsonb('parameters_used').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('report_templates', (table) => {
    table.text('id').primary();
    table.text('template_name').notNullable();
    table.text('description');
    table.text('report_type').notNullable();
    table.jsonb('template_content').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.jsonb('parameters').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.text('created_by');
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.boolean('is_public').notNullable().defaultTo(true);
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('licenses', (table) => {
    table.text('id').primary();
    table.text('license_key').notNullable().unique();
    table.text('license_type').notNullable();
    table.integer('max_users');
    table.integer('max_agents');
    table.jsonb('features').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.text('issued_to').notNullable();
    table.timestamp('issued_at', { useTz: true }).notNullable();
    table.timestamp('expires_at', { useTz: true }).notNullable();
    table.text('status').notNullable().defaultTo('active');
    table.integer('used_users').notNullable().defaultTo(0);
    table.integer('used_agents').notNullable().defaultTo(0);
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  await knex.schema.createTable('system_settings', (table) => {
    table.text('id').primary();
    table.text('setting_key').notNullable().unique();
    table.jsonb('setting_value').notNullable().defaultTo(knex.raw("'null'::jsonb"));
    table.text('setting_type').notNullable();
    table.text('category').notNullable();
    table.text('description');
    table.boolean('is_sensitive').notNullable().defaultTo(false);
    table.text('updated_by');
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
  });

  const seedIdsToDelete = {
    threat_events: ['threat-wazuh-001', 'threat-misp-001', 'threat-hive-001'],
    assets: ['asset-frontend', 'asset-backend', 'asset-wazuh', 'asset-misp'],
    honeypots: ['hp-ssh-001', 'hp-web-001'],
    threat_intelligence: ['ioc-001', 'ioc-002'],
    integrations: ['int-wazuh', 'int-misp', 'int-thehive', 'int-cortex'],
    cloud_resources: ['cloud-001', 'cloud-002'],
    alerts: ['alert-threat-wazuh-001', 'alert-threat-misp-001', 'alert-threat-hive-001'],
    forensic_cases: ['case-for-001', 'case-for-002', 'case-for-003'],
    detection_rules: ['rule-bruteforce'],
    playbooks: ['playbook-containment']
  };

  for (const [tableName, ids] of Object.entries(seedIdsToDelete)) {
    await knex(tableName).whereIn('id', ids).del();
  }
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('system_settings');
  await knex.schema.dropTableIfExists('licenses');
  await knex.schema.dropTableIfExists('report_templates');
  await knex.schema.dropTableIfExists('generated_reports');
  await knex.schema.dropTableIfExists('hunting_queries');
  await knex.schema.dropTableIfExists('threat_hunts');
  await knex.schema.dropTableIfExists('executive_metrics');
  await knex.schema.dropTableIfExists('zero_trust_devices');
  await knex.schema.dropTableIfExists('zero_trust_policies');
  await knex.schema.dropTableIfExists('compliance_assessments');
  await knex.schema.dropTableIfExists('compliance_frameworks');
};
