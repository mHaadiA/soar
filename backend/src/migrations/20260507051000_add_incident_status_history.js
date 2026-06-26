exports.up = async function up(knex) {
  await knex.schema.alterTable('incidents', (table) => {
    table.jsonb('status_history').notNullable().defaultTo(knex.raw("'[]'::jsonb"));
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('incidents', (table) => {
    table.dropColumn('status_history');
  });
};
