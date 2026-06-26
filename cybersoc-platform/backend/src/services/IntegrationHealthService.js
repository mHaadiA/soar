const axios = require('axios');

class IntegrationHealthService {
  async checkHealth(integration) {
    if (!integration.config) return 'error';
    const config = typeof integration.config === 'string' ? JSON.parse(integration.config) : integration.config;
    
    try {
      // Basic connectivity check: ping endpoint/version if possible
      // This is a generic check; can be specialized by vendor
      await axios.get(`${config.endpoint}/health || ${config.endpoint}`, { timeout: 5000 });
      return 'healthy';
    } catch (e) {
      return 'stale'; // Service registered but unreachable
    }
  }
}
module.exports = new IntegrationHealthService();
