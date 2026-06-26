exports.up = async function(knex) {
  await knex.schema.createTable('containment_actions', (table) => {
    table.text('id').primary();
    table.text('incident_id').notNullable();
    table.text('action_type').notNullable(); // e.g., 'isolate_host', 'block_ip'
    table.text('status').notNullable(); // 'pending', 'executed', 'failed'
    table.text('executed_by');
    table.timestamp('created_at').defaultTo(knex.fn.now());
  });
};
exports.down = async function(knex) {
  await knex.schema.dropTableIfExists('containment_actions');
};
