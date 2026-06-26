import axios from 'axios'

const API_BASE_URL = import.meta.env.VITE_API_URL || '/api'

const apiClient = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json'
  },
  timeout: 30000
})

// Request interceptor to add auth token
apiClient.interceptors.request.use(
  (config) => {
    const token = localStorage.getItem('authToken')
    if (token) {
      config.headers.Authorization = `Bearer ${token}`
    }
    return config
  },
  (error) => Promise.reject(error)
)

// Response interceptor for error handling
apiClient.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401) {
      localStorage.removeItem('authToken')
      window.location.href = '/login'
    }
    return Promise.reject(error)
  }
)

export const dashboardAPI = {
  getCommandCenter: () => apiClient.get('/dashboard/command-center'),
  getStats: () => apiClient.get('/dashboard/stats')
}

export const alertsAPI = {
  getAll: (params) => apiClient.get('/alerts', { params }),
  getById: (id) => apiClient.get(`/alerts/${id}`),
  updateStatus: (id, status) => apiClient.patch(`/alerts/${id}/status`, { status }),
  promote: (id) => apiClient.post(`/alerts/${id}/promote`)
}

export const incidentsAPI = {
  getAll: (params) => apiClient.get('/incidents', { params }),
  getById: (id) => apiClient.get(`/incidents/${id}`),
  create: (data) => apiClient.post('/incidents', data),
  update: (id, data) => apiClient.put(`/incidents/${id}`, data),
  updateStatus: (id, status) => apiClient.patch(`/incidents/${id}/status`, { status })
}

export const assetsAPI = {
  getAll: (params) => apiClient.get('/assets', { params }),
  getById: (id) => apiClient.get(`/assets/${id}`),
  update: (id, data) => apiClient.put(`/assets/${id}`, data)
}

export const integrationsAPI = {
  getAll: () => apiClient.get('/integrations'),
  getById: (id) => apiClient.get(`/integrations/${id}`),
  create: (data) => apiClient.post('/integrations', data),
  update: (id, data) => apiClient.put(`/integrations/${id}`, data),
  delete: (id) => apiClient.delete(`/integrations/${id}`),
  testConnection: (id) => apiClient.post(`/integrations/${id}/test`)
}

export const complianceAPI = {
  getFrameworks: () => apiClient.get('/compliance/frameworks'),
  getEvidence: (framework) => apiClient.get(`/compliance/${framework}/evidence`),
  getGaps: (framework) => apiClient.get(`/compliance/${framework}/gaps`)
}

export const executiveAPI = {
  getScorecard: () => apiClient.get('/executive/scorecard'),
  getMetrics: () => apiClient.get('/executive/metrics'),
  getReports: () => apiClient.get('/executive/reports')
}

export const threatHuntingAPI = {
  search: (query) => apiClient.post('/threat-hunting/search', query),
  getIOCs: () => apiClient.get('/threat-hunting/iocs'),
  addIOC: (data) => apiClient.post('/threat-hunting/iocs', data)
}

export const authAPI = {
  login: (credentials) => apiClient.post('/auth/login', credentials),
  logout: () => apiClient.post('/auth/logout'),
  refreshToken: () => apiClient.post('/auth/refresh'),
  getCurrentUser: () => apiClient.get('/auth/me')
}

export default apiClient
