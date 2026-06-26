exports.up = async function up(knex) {
  await knex.schema.createTable('incidents', (table) => {
    table.text('id').primary();
    table.text('incident_number').notNullable().unique();
    table.text('title').notNullable();
    table.text('description').notNullable();
    table.text('severity').notNullable();
    table.text('status').notNullable().defaultTo('open');
    table.text('source_type').notNullable().defaultTo('manual');
    table.text('source_id');
    table.text('owner');
    table.text('assigned_to');
    table.jsonb('tags').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.jsonb('context').notNullable().defaultTo(knex.raw("'{}'::jsonb"));
    table.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    table.timestamp('closed_at', { useTz: true });
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('incidents');
};
