const WAZUH_URL = import.meta.env.VITE_WAZUH_URL || 'http://localhost:55000';
const WAZUH_USER = import.meta.env.VITE_WAZUH_USER || 'wazuh-wui';
const WAZUH_PASS = import.meta.env.VITE_WAZUH_PASS || 'wazuh-wui';
const SKIP_SSL = import.meta.env.VITE_WAZUH_SKIP_SSL_VERIFY === 'true';

let authToken = null;

const fetchApi = async (endpoint, options = {}) => {
  const url = `${WAZUH_URL}${endpoint}`;
  
  // Auto-login if no token
  if (!authToken && !endpoint.includes('/security/user/authenticate')) {
    await login();
  }

  const headers = {
    'Authorization': `Bearer ${authToken}`,
    'Content-Type': 'application/json',
    ...options.headers,
  };

  try {
    const response = await fetch(url, {
      ...options,
      headers,
    });
    
    if (response.status === 401) {
      await login(); // Token expired, retry login
      headers['Authorization'] = `Bearer ${authToken}`;
      return fetchApi(endpoint, options);
    }

    if (!response.ok) throw new Error(`API Error: ${response.statusText}`);
    return await response.json();
  } catch (error) {
    console.error('Wazuh API Error:', error);
    // Fallback mock data for demo if API fails
    return getMockData(endpoint); 
  }
};

const login = async () => {
  try {
    const response = await fetch(`${WAZUH_URL}/security/user/authenticate`, {
      method: 'POST',
      headers: {
        'Authorization': 'Basic ' + btoa(`${WAZUH_USER}:${WAZUH_PASS}`),
        'Content-Type': 'application/json',
      },
    });
    if (!response.ok) throw new Error('Login failed');
    const data = await response.json();
    authToken = data.data.token;
  } catch (error) {
    console.error('Wazuh Login Failed:', error);
    authToken = 'mock-token';
  }
};

// Mock data fallback for demonstration if Wazuh is unreachable
const getMockData = (endpoint) => {
  if (endpoint.includes('/agents')) return { data: { affected: 5, items: [{ id: '001', name: 'ubuntu-server', status: 'active', ip: '10.50.35.186' }, { id: '002', name: 'web-server', status: 'active', ip: '10.50.35.10' }] } };
  if (endpoint.includes('/manager/status')) return { data: { running: true } };
  if (endpoint.includes('/alerts')) return { data: { affected: 12, items: Array(12).fill({ level: 7, rule: { description: 'SSH brute force attempt' }, timestamp: new Date().toISOString() }) } };
  return { data: { affected: 0, items: [] } };
};

export const wazuhApi = {
  getAgents: () => fetchApi('/agents?limit=10'),
  getAlerts: (limit = 50) => fetchApi(`/alerts?limit=${limit}`),
  getOverview: () => Promise.all([fetchApi('/agents/summary/status'), fetchApi('/alerts/summary')]),
  getIncidents: () => fetchApi('/alerts?level_gte=7&limit=20'),
};
