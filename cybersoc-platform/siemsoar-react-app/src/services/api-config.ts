// Auto-detect API endpoints
export const getAPIEndpoints = () => {
  // Try different possible endpoints
  const endpoints = {
    wazuh: [
      'http://localhost:55000',
      'http://127.0.0.1:55000',
      'http://10.50.35.186:55000',
      'http://cybersoc-wazuh-manager-1:55000',
    ],
    elasticsearch: [
      'http://localhost:9200',
      'http://localhost:9201',
      'http://127.0.0.1:9200',
      'http://10.50.35.186:9200',
    ],
    thehive: [
      'http://localhost:9000',
      'http://127.0.0.1:9000',
      'http://10.50.35.186:9000',
    ]
  };
  return endpoints;
};

// Use environment variable or default
export const WAZUH_API_URL = import.meta.env.VITE_WAZUH_API_URL || 'http://localhost:55000';
export const WAZUH_USER = import.meta.env.VITE_WAZUH_USER || 'admin';
export const WAZUH_PASSWORD = import.meta.env.VITE_WAZUH_PASSWORD || 'admin';
export const THEHIVE_API_URL = import.meta.env.VITE_THEHIVE_API_URL || 'http://localhost:9000';
export const ELASTICSEARCH_URL = import.meta.env.VITE_ELASTICSEARCH_URL || 'http://localhost:9200';
