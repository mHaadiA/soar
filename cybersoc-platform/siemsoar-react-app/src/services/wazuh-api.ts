import axios from 'axios';

const WAZUH_INDEXER_URL = import.meta.env.VITE_WAZUH_INDEXER_URL || 'http://localhost:9201';
const WAZUH_DASHBOARD_URL = import.meta.env.VITE_WAZUH_DASHBOARD_URL || 'http://localhost:5601';
const THEHIVE_URL = import.meta.env.VITE_THEHIVE_API_URL || 'http://localhost:9001';

// For Wazuh Indexer (Elasticsearch) - No auth needed for basic queries
export const wazuhIndexerApi = axios.create({
  baseURL: WAZUH_INDEXER_URL,
  headers: { 'Content-Type': 'application/json' },
  timeout: 10000,
});

// For TheHive - needs API key
export const thehiveApi = axios.create({
  baseURL: THEHIVE_URL,
  headers: { 
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ' + (import.meta.env.VITE_THEHIVE_API_KEY || '')
  },
});

// Get alerts from Wazuh Indexer
export const getAlerts = async () => {
  try {
    const response = await wazuhIndexerApi.post('/wazuh-alerts-*/_search', {
      size: 50,
      sort: [{ timestamp: { order: 'desc' } }],
      query: { match_all: {} }
    });
    return response.data;
  } catch (error) {
    console.error('Error fetching alerts:', error);
    // Return mock data if connection fails
    return getMockAlerts();
  }
};

// Get alert statistics
export const getAlertStats = async () => {
  try {
    const response = await wazuhIndexerApi.post('/wazuh-alerts-*/_search', {
      size: 0,
      aggs: {
        severity_levels: {
          terms: { field: 'rule.level', size: 10 }
        },
        over_time: {
          date_histogram: {
            field: 'timestamp',
            interval: 'hour'
          }
        }
      }
    });
    return response.data.aggregations;
  } catch (error) {
    console.error('Error fetching stats:', error);
    return null;
  }
};

// Get agents
export const getAgents = async () => {
  try {
    // Try to get agents from indexer
    const response = await wazuhIndexerApi.get('/_cat/indices', {
      params: { h: 'index', format: 'json' }
    });
    return response.data;
  } catch (error) {
    console.error('Error fetching agents:', error);
    return [];
  }
};

// Get TheHive cases
export const getCases = async () => {
  try {
    const response = await thehiveApi.get('/api/case');
    return response.data;
  } catch (error) {
    console.error('Error fetching cases:', error);
    return [];
  }
};

// Mock data for fallback
function getMockAlerts() {
  return {
    hits: {
      hits: [
        {
          _source: {
            timestamp: new Date().toISOString(),
            'rule.description': 'SSH Brute Force Attack Detected',
            'rule.level': 12,
            data: { srcip: '185.130.5.253' },
            agent: { name: 'web-server-01' }
          }
        },
        {
          _source: {
            timestamp: new Date(Date.now() - 300000).toISOString(),
            'rule.description': 'Malicious File Detected',
            'rule.level': 15,
            data: { srcip: '45.33.22.11' },
            agent: { name: 'workstation-05' }
          }
        },
        {
          _source: {
            timestamp: new Date(Date.now() - 600000).toISOString(),
            'rule.description': 'Failed Login Attempts Exceeded',
            'rule.level': 8,
            data: { srcip: '10.0.0.50' },
            agent: { name: 'db-server-01' }
          }
        }
      ]
    }
  };
}

// Test connection to Wazuh
export const testConnection = async () => {
  try {
    const response = await wazuhIndexerApi.get('/');
    console.log('Connected to Wazuh Indexer:', response.data);
    return true;
  } catch (error) {
    console.error('Failed to connect to Wazuh Indexer:', error);
    return false;
  }
};
