exports.up = async function up(knex) {
  const hasObservations = await knex.schema.hasTable('asset_baseline_observations');
  if (!hasObservations) {
    await knex.schema.createTable('asset_baseline_observations', (table) => {
      table.text('id').primary();
      table.text('asset_id').notNullable().references('id').inTable('assets').onDelete('CASCADE');
      table.integer('risk_score').notNullable().defaultTo(0);
      table.integer('vulnerability_count').notNullable().defaultTo(0);
      table.integer('open_ports_count').notNullable().defaultTo(0);
      table.text('asset_status').notNullable().defaultTo('online');
      table.timestamp('observed_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }

  const hasProfiles = await knex.schema.hasTable('asset_baseline_profiles');
  if (!hasProfiles) {
    await knex.schema.createTable('asset_baseline_profiles', (table) => {
      table.text('asset_id').primary().references('id').inTable('assets').onDelete('CASCADE');
      table.decimal('mean_risk_score', 10, 2).notNullable().defaultTo(0);
      table.decimal('std_risk_score', 10, 2).notNullable().defaultTo(0);
      table.decimal('mean_vulnerability_count', 10, 2).notNullable().defaultTo(0);
      table.decimal('std_vulnerability_count', 10, 2).notNullable().defaultTo(0);
      table.decimal('mean_open_ports_count', 10, 2).notNullable().defaultTo(0);
      table.decimal('std_open_ports_count', 10, 2).notNullable().defaultTo(0);
      table.integer('sample_size').notNullable().defaultTo(0);
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }

  const hasDeviations = await knex.schema.hasTable('asset_baseline_deviations');
  if (!hasDeviations) {
    await knex.schema.createTable('asset_baseline_deviations', (table) => {
      table.text('id').primary();
      table.text('asset_id').notNullable().references('id').inTable('assets').onDelete('CASCADE');
      table.text('severity').notNullable().defaultTo('medium');
      table.decimal('anomaly_score', 10, 4).notNullable().defaultTo(0);
      table.text('summary').notNullable();
      table.jsonb('details').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
      table.text('status').notNullable().defaultTo('open');
      table.timestamp('detected_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('resolved_at', { useTz: true });
      table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('asset_baseline_deviations');
  await knex.schema.dropTableIfExists('asset_baseline_profiles');
  await knex.schema.dropTableIfExists('asset_baseline_observations');
};
