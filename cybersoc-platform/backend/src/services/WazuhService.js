const axios = require('axios');
const https = require('https');

class WazuhService {
  constructor() {
    this.endpoint = process.env.WAZUH_API_URL || 'https://cybersoc-wazuh-manager-1:55000';
    this.username = process.env.WAZUH_API_USER || process.env.WAZUH_API_USERNAME || '';
    this.password = process.env.WAZUH_API_PASSWORD || '';
    this.token = null;
    this.tokenUntil = 0;
    this.agent = new https.Agent({
      rejectUnauthorized: String(process.env.WAZUH_API_VERIFY_SSL || process.env.WAZUH_API_VERIFY_TLS || 'false') === 'true'
    });
  }

  async getToken() {
    if (this.token && Date.now() < this.tokenUntil) {
      return this.token;
    }

    if (!this.username || !this.password) {
      throw new Error('WAZUH_API_USER or WAZUH_API_PASSWORD is not configured');
    }

    const response = await axios.get(`${this.endpoint}/security/user/authenticate?raw=true`, {
      auth: {
        username: this.username,
        password: this.password
      },
      httpsAgent: this.agent,
      timeout: 10000,
      responseType: 'text'
    });

    this.token = String(response.data).trim();
    this.tokenUntil = Date.now() + 5 * 60 * 1000;
    return this.token;
  }

  async request(path) {
    const token = await this.getToken();
    const response = await axios.get(`${this.endpoint}${path}`, {
      headers: { Authorization: `Bearer ${token}` },
      httpsAgent: this.agent,
      timeout: 15000
    });
    return response.data;
  }

  async getStatus() {
    try {
      return await this.request('/manager/status');
    } catch (error) {
      return { error: 'Failed to connect to Wazuh Manager', reason: error.response ? `HTTP ${error.response.status}` : error.message };
    }
  }

  async getAgents() {
    try {
      return await this.request('/agents?select=id,name,status,ip,os,version,group,lastKeepAlive');
    } catch (error) {
      return { error: 'Failed to fetch agents', reason: error.response ? `HTTP ${error.response.status}` : error.message };
    }
  }
}

module.exports = WazuhService;
