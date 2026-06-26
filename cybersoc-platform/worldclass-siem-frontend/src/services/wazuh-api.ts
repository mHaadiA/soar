import axios from 'axios';

const WAZUH_API_URL = import.meta.env.VITE_WAZUH_API_URL || 'http://10.50.35.186:55000';
const WAZUH_USER = import.meta.env.VITE_WAZUH_USER || 'admin';
const WAZUH_PASSWORD = import.meta.env.VITE_WAZUH_PASSWORD || 'admin';

// Mock data for when API is not available
const mockAlerts = [
  {
    _source: {
      timestamp: new Date().toISOString(),
      'rule.description': 'SSH Brute Force Attack Detected',
      'rule.level': 12,
      data: { srcip: '192.168.1.100' },
      agent: { name: 'web-server-01' }
    }
  },
  {
    _source: {
      timestamp: new Date(Date.now() - 300000).toISOString(),
      'rule.description': 'Failed Login Attempts Exceeded',
      'rule.level': 8,
      data: { srcip: '10.0.0.50' },
      agent: { name: 'db-server-01' }
    }
  },
  {
    _source: {
      timestamp: new Date(Date.now() - 600000).toISOString(),
      'rule.description': 'Malicious File Detected',
      'rule.level': 15,
      data: { srcip: '45.33.22.11' },
      agent: { name: 'workstation-05' }
    }
  },
  {
    _source: {
      timestamp: new Date(Date.now() - 900000).toISOString(),
      'rule.description': 'Suspicious Process Execution',
      'rule.level': 10,
      data: { srcip: '192.168.1.200' },
      agent: { name: 'app-server-02' }
    }
  },
  {
    _source: {
      timestamp: new Date(Date.now() - 1200000).toISOString(),
      'rule.description': 'Firewall Block Alert',
      'rule.level': 6,
      data: { srcip: '8.8.8.8' },
      agent: { name: 'firewall-01' }
    }
  }
];

const wazuhApi = axios.create({
  baseURL: WAZUH_API_URL,
  auth: {
    username: WAZUH_USER,
    password: WAZUH_PASSWORD,
  },
  headers: {
    'Content-Type': 'application/json',
  },
  timeout: 10000,
});

// Get alerts from Elasticsearch index
export const getAlerts = async (params: {
  limit?: number;
  offset?: number;
  rule_level?: number;
  search?: string;
}) => {
  try {
    // Try to fetch from Wazuh indexer
    const response = await wazuhApi.post('/elasticsearch/_search', {
      index: 'wazuh-alerts-*',
      size: params.limit || 100,
      from: params.offset || 0,
      query: {
        bool: {
          must: [
            ...(params.rule_level ? [{
              range: {
                'rule.level': { gte: params.rule_level }
              }
            }] : []),
            ...(params.search ? [{
              query_string: {
                query: `*${params.search}*`,
                fields: ['rule.description', 'agent.name', 'data.srcip']
              }
            }] : [])
          ]
        }
      },
      sort: [{ timestamp: 'desc' }]
    });
    
    return response.data;
  } catch (error) {
    console.warn('Using mock data for alerts');
    // Return mock data
    return {
      hits: {
        hits: mockAlerts.slice(0, params.limit || 50),
        total: { value: mockAlerts.length }
      }
    };
  }
};

// Get alert statistics
export const getAlertStats = async (timeRange: string = '24h') => {
  try {
    const response = await wazuhApi.post('/elasticsearch/_search', {
      index: 'wazuh-alerts-*',
      size: 0,
      query: {
        range: {
          timestamp: {
            gte: `now-${timeRange}`,
            lte: 'now'
          }
        }
      },
      aggs: {
        severity_levels: {
          terms: { field: 'rule.level', size: 10 }
        },
        top_rules: {
          terms: { field: 'rule.description', size: 10 }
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
    console.warn('Using mock stats');
    return null;
  }
};

// Get agents list
export const getAgents = async () => {
  try {
    const response = await wazuhApi.get('/agents');
    return response.data;
  } catch (error) {
    console.warn('Using mock agents');
    return {
      data: {
        affected_items: [
          { id: '001', name: 'web-server-01', status: 'active', ip: '192.168.1.10', version: '4.7.0' },
          { id: '002', name: 'db-server-01', status: 'active', ip: '192.168.1.20', version: '4.7.0' },
          { id: '003', name: 'app-server-02', status: 'active', ip: '192.168.1.30', version: '4.7.0' },
          { id: '004', name: 'workstation-05', status: 'disconnected', ip: '192.168.1.100', version: '4.7.0' },
          { id: '005', name: 'firewall-01', status: 'active', ip: '192.168.1.1', version: '4.7.0' },
        ]
      }
    };
  }
};

export default wazuhApi;
