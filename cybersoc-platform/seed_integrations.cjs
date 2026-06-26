const knex = require('knex')(require('./backend/src/config/database'));

async function run() {
  try {
    const services = [
      { id: 'int-wazuh', name: 'Wazuh', vendor: 'wazuh', type: 'wazuh', status: 'configured', config: JSON.stringify({ endpoint: 'https://wazuh-manager:55000' }) },
      { id: 'int-thehive', name: 'TheHive', vendor: 'thehive', type: 'thehive', status: 'configured', config: JSON.stringify({ endpoint: 'http://thehive:9000' }) },
      { id: 'int-cortex', name: 'Cortex', vendor: 'cortex', type: 'cortex', status: 'configured', config: JSON.stringify({ endpoint: 'http://cortex:9001' }) },
      { id: 'int-misp', name: 'MISP', vendor: 'misp', type: 'misp', status: 'configured', config: JSON.stringify({ endpoint: 'https://misp' }) }
    ];
    for (const s of services) {
      await knex('integrations').insert(s).onConflict('id').merge();
    }
    console.log('Seed successful');
  } catch (e) {
    console.error(e);
  } finally {
    process.exit(0);
  }
}
run();
