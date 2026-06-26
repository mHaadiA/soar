exports.up = async function up(knex) {
  const hasAssessmentControlId = await knex.schema.hasColumn('compliance_assessments', 'control_id');
  if (!hasAssessmentControlId) {
    await knex.schema.alterTable('compliance_assessments', (table) => {
      table.text('control_id');
    });
  }

  const hasComplianceControls = await knex.schema.hasTable('compliance_controls');
  if (!hasComplianceControls) {
    await knex.schema.createTable('compliance_controls', (table) => {
      table.text('id').primary();
      table.text('framework_id').notNullable().references('id').inTable('compliance_frameworks').onDelete('CASCADE');
      table.text('control_id').notNullable();
      table.text('control_name').notNullable();
      table.text('description');
      table.text('category');
      table.text('verification_type').notNullable().defaultTo('manual');
      table.jsonb('evidence_query').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
      table.text('implementation_guidance');
      table.text('testing_procedures');
      table.boolean('required').notNullable().defaultTo(true);
      table.boolean('automated').notNullable().defaultTo(false);
      table.boolean('enabled').notNullable().defaultTo(true);
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.unique(['framework_id', 'control_id']);
    });
  }

  const hasComplianceEvidence = await knex.schema.hasTable('compliance_evidence');
  if (!hasComplianceEvidence) {
    await knex.schema.createTable('compliance_evidence', (table) => {
      table.text('id').primary();
      table.text('framework_id').notNullable().references('id').inTable('compliance_frameworks').onDelete('CASCADE');
      table.text('control_id').notNullable();
      table.text('source_type').notNullable();
      table.text('source_id');
      table.text('result').notNullable().defaultTo('partial');
      table.text('summary').notNullable();
      table.jsonb('details').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
      table.timestamp('collected_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }

  const hasAssetVulnerabilities = await knex.schema.hasTable('asset_vulnerabilities');
  if (!hasAssetVulnerabilities) {
    await knex.schema.createTable('asset_vulnerabilities', (table) => {
      table.text('id').primary();
      table.text('asset_id').notNullable().references('id').inTable('assets').onDelete('CASCADE');
      table.text('cve');
      table.text('title').notNullable();
      table.text('severity').notNullable().defaultTo('medium');
      table.decimal('cvss', 4, 1);
      table.text('status').notNullable().defaultTo('open');
      table.text('source').notNullable().defaultTo('manual');
      table.text('evidence');
      table.text('remediation');
      table.timestamp('detected_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('last_seen', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }

  const baselineFramework = await knex('compliance_frameworks')
    .where({ id: 'framework-cybersoc-operational-baseline' })
    .first();
  if (!baselineFramework) {
    const now = new Date();
    await knex('compliance_frameworks').insert({
      id: 'framework-cybersoc-operational-baseline',
      framework_name: 'CyberSOC Operational Baseline',
      framework_code: 'CYBERSOC-BASELINE',
      version: '1.0',
      description: 'Internal operational control set verified against live CyberSOC platform data.',
      authority: 'Internal SOC Governance',
      category: 'internal',
      enabled: true,
      controls_count: 5,
      created_at: now,
      updated_at: now
    });
  }

  const [{ count: controlCount }] = await knex('compliance_controls').count({ count: '*' });
  if (Number(controlCount) === 0) {
    const now = new Date();
    await knex.batchInsert('compliance_controls', [
      {
        id: 'control-asset-inventory',
        framework_id: 'framework-cybersoc-operational-baseline',
        control_id: 'CSB-01',
        control_name: 'Asset inventory coverage',
        description: 'Inventory must contain real discovered or manually verified assets.',
        category: 'asset-management',
        verification_type: 'asset_inventory',
        implementation_guidance: 'Use subnet discovery or approved integrations to populate assets.',
        testing_procedures: 'Count assets and stale inventory records from the assets table.',
        required: true,
        automated: true,
        enabled: true,
        created_at: now,
        updated_at: now
      },
      {
        id: 'control-vulnerability-management',
        framework_id: 'framework-cybersoc-operational-baseline',
        control_id: 'CSB-02',
        control_name: 'Vulnerability management',
        description: 'Open high and critical asset vulnerabilities must be tracked and remediated.',
        category: 'risk-management',
        verification_type: 'vulnerability_management',
        implementation_guidance: 'Import scanner findings or record validated vulnerabilities against assets.',
        testing_procedures: 'Count open high and critical findings from asset_vulnerabilities.',
        required: true,
        automated: true,
        enabled: true,
        created_at: now,
        updated_at: now
      },
      {
        id: 'control-integration-health',
        framework_id: 'framework-cybersoc-operational-baseline',
        control_id: 'CSB-03',
        control_name: 'Integration health',
        description: 'Configured integrations must report a connected state.',
        category: 'monitoring',
        verification_type: 'integration_health',
        implementation_guidance: 'Configure live integrations and test connectivity.',
        testing_procedures: 'Compare connected integrations against total configured integrations.',
        required: true,
        automated: true,
        enabled: true,
        created_at: now,
        updated_at: now
      },
      {
        id: 'control-syslog-ingestion',
        framework_id: 'framework-cybersoc-operational-baseline',
        control_id: 'CSB-04',
        control_name: 'Syslog ingestion',
        description: 'Syslog integrations must receive telemetry into the platform.',
        category: 'telemetry',
        verification_type: 'syslog_ingestion',
        implementation_guidance: 'Forward Sangfor EDR or other syslog telemetry to the configured listener.',
        testing_procedures: 'Check syslog integration counters and recent threat events.',
        required: true,
        automated: true,
        enabled: true,
        created_at: now,
        updated_at: now
      },
      {
        id: 'control-incident-response',
        framework_id: 'framework-cybersoc-operational-baseline',
        control_id: 'CSB-05',
        control_name: 'Incident response lifecycle',
        description: 'Security events must be triaged through incident response workflows when applicable.',
        category: 'response',
        verification_type: 'incident_response',
        implementation_guidance: 'Create and update incidents from alerts or analyst investigations.',
        testing_procedures: 'Review incident records and currently open lifecycle state.',
        required: true,
        automated: true,
        enabled: true,
        created_at: now,
        updated_at: now
      }
    ], 50);
  }
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('asset_vulnerabilities');
  await knex.schema.dropTableIfExists('compliance_evidence');
  await knex.schema.dropTableIfExists('compliance_controls');
  const hasAssessmentControlId = await knex.schema.hasColumn('compliance_assessments', 'control_id');
  if (hasAssessmentControlId) {
    await knex.schema.alterTable('compliance_assessments', (table) => {
      table.dropColumn('control_id');
    });
  }
};
