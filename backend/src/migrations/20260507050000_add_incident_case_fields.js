exports.up = async function up(knex) {
  await knex.schema.alterTable('incidents', (table) => {
    table.text('resolution_summary');
    table.jsonb('notes').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
    table.timestamp('due_at', { useTz: true });
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('incidents', (table) => {
    table.dropColumn('resolution_summary');
    table.dropColumn('notes');
    table.dropColumn('due_at');
  });
};
