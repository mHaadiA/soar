import React, { useState, useEffect } from 'react';
import { Plus, Search, Filter, Eye, Edit, Trash2, AlertCircle, CheckCircle, Clock, ExternalLink } from 'lucide-react';
import toast from 'react-hot-toast';

interface Case {
  id: string;
  title: string;
  description: string;
  severity: 'low' | 'medium' | 'high' | 'critical';
  status: 'open' | 'in-progress' | 'resolved' | 'closed';
  createdAt: string;
  updatedAt: string;
  assignee: string;
  tags: string[];
  alerts: string[];
}

// Mock cases data
const mockCases: Case[] = [
  {
    id: 'CASE-001',
    title: 'SSH Brute Force Attack from Multiple IPs',
    description: 'Multiple failed SSH login attempts detected from various IP addresses targeting web servers',
    severity: 'high',
    status: 'in-progress',
    createdAt: new Date(Date.now() - 2 * 3600000).toISOString(),
    updatedAt: new Date(Date.now() - 1 * 3600000).toISOString(),
    assignee: 'Security Analyst',
    tags: ['brute-force', 'ssh', 'authentication'],
    alerts: ['ALT-001', 'ALT-002', 'ALT-003']
  },
  {
    id: 'CASE-002',
    title: 'Malware Detection on Workstation',
    description: 'Suspicious executable detected on user workstation, potential ransomware behavior',
    severity: 'critical',
    status: 'open',
    createdAt: new Date(Date.now() - 5 * 3600000).toISOString(),
    updatedAt: new Date(Date.now() - 5 * 3600000).toISOString(),
    assignee: 'Unassigned',
    tags: ['malware', 'ransomware', 'endpoint'],
    alerts: ['ALT-004']
  },
  {
    id: 'CASE-003',
    title: 'Failed Database Login Attempts',
    description: 'Multiple failed login attempts to production database from unauthorized IP',
    severity: 'medium',
    status: 'resolved',
    createdAt: new Date(Date.now() - 24 * 3600000).toISOString(),
    updatedAt: new Date(Date.now() - 2 * 3600000).toISOString(),
    assignee: 'DBA Team',
    tags: ['database', 'authentication', 'unauthorized'],
    alerts: ['ALT-005', 'ALT-006']
  }
];

export default function Cases() {
  const [cases, setCases] = useState<Case[]>([]);
  const [loading, setLoading] = useState(true);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterStatus, setFilterStatus] = useState('all');
  const [newCase, setNewCase] = useState({
    title: '',
    description: '',
    severity: 'medium' as const,
    tags: ''
  });

  useEffect(() => {
    fetchCases();
  }, []);

  const fetchCases = async () => {
    try {
      // Try to fetch from TheHive API
      // const response = await thehiveApi.get('/cases');
      // setCases(response.data);
      
      // Using mock data for now
      setTimeout(() => {
        setCases(mockCases);
        setLoading(false);
      }, 500);
    } catch (error) {
      console.error('Error fetching cases:', error);
      setCases(mockCases);
      setLoading(false);
      toast.error('Using demo case data');
    }
  };

  const createCase = async () => {
    if (!newCase.title || !newCase.description) {
      toast.error('Please fill in all required fields');
      return;
    }

    const caseToCreate = {
      id: `CASE-${String(cases.length + 1).padStart(3, '0')}`,
      ...newCase,
      tags: newCase.tags.split(',').map(t => t.trim()),
      status: 'open' as const,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      assignee: 'Current User',
      alerts: []
    };

    setCases([caseToCreate, ...cases]);
    setShowCreateModal(false);
    setNewCase({ title: '', description: '', severity: 'medium', tags: '' });
    toast.success('Case created successfully');
  };

  const updateCaseStatus = async (caseId: string, newStatus: Case['status']) => {
    setCases(cases.map(c => 
      c.id === caseId ? { ...c, status: newStatus, updatedAt: new Date().toISOString() } : c
    ));
    toast.success(`Case status updated to ${newStatus}`);
  };

  const deleteCase = async (caseId: string) => {
    if (confirm('Are you sure you want to delete this case?')) {
      setCases(cases.filter(c => c.id !== caseId));
      toast.success('Case deleted successfully');
    }
  };

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical': return 'bg-red-100 text-red-800';
      case 'high': return 'bg-orange-100 text-orange-800';
      case 'medium': return 'bg-yellow-100 text-yellow-800';
      default: return 'bg-blue-100 text-blue-800';
    }
  };

  const getStatusColor = (status: string) => {
    switch (status) {
      case 'open': return 'bg-red-100 text-red-800';
      case 'in-progress': return 'bg-blue-100 text-blue-800';
      case 'resolved': return 'bg-green-100 text-green-800';
      default: return 'bg-gray-100 text-gray-800';
    }
  };

  const filteredCases = cases.filter(c => {
    const matchesSearch = c.title.toLowerCase().includes(searchTerm.toLowerCase()) ||
                         c.description.toLowerCase().includes(searchTerm.toLowerCase());
    const matchesStatus = filterStatus === 'all' || c.status === filterStatus;
    return matchesSearch && matchesStatus;
  });

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
          <p className="mt-4 text-gray-600">Loading cases...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="p-6">
      {/* Header */}
      <div className="flex justify-between items-center mb-8">
        <div>
          <h1 className="text-2xl font-semibold text-gray-900">Case Management</h1>
          <p className="text-gray-600 mt-1">Investigate and manage security incidents</p>
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="bg-blue-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-blue-700 transition-colors"
        >
          <Plus className="w-5 h-5" />
          New Case
        </button>
      </div>

      {/* Filters */}
      <div className="bg-white rounded-lg shadow p-4 mb-6">
        <div className="flex flex-wrap gap-4">
          <div className="flex-1 min-w-[200px]">
            <div className="relative">
              <Search className="absolute left-3 top-2.5 w-5 h-5 text-gray-400" />
              <input
                type="text"
                placeholder="Search cases..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
            </div>
          </div>
          <select
            value={filterStatus}
            onChange={(e) => setFilterStatus(e.target.value)}
            className="px-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="all">All Status</option>
            <option value="open">Open</option>
            <option value="in-progress">In Progress</option>
            <option value="resolved">Resolved</option>
            <option value="closed">Closed</option>
          </select>
        </div>
      </div>

      {/* Cases Grid */}
      <div className="grid grid-cols-1 gap-6">
        {filteredCases.map((caseItem) => (
          <div key={caseItem.id} className="bg-white rounded-lg shadow p-6 hover:shadow-lg transition-shadow">
            <div className="flex justify-between items-start mb-4">
              <div className="flex items-center gap-3">
                <h3 className="text-lg font-semibold text-gray-900">{caseItem.id}</h3>
                <span className={`px-2 py-1 rounded text-xs font-semibold ${getSeverityColor(caseItem.severity)}`}>
                  {caseItem.severity.toUpperCase()}
                </span>
                <span className={`px-2 py-1 rounded text-xs font-semibold ${getStatusColor(caseItem.status)}`}>
                  {caseItem.status.toUpperCase()}
                </span>
              </div>
              <div className="flex gap-2">
                <button
                  onClick={() => updateCaseStatus(caseItem.id, 'in-progress')}
                  className="p-2 text-blue-600 hover:bg-blue-50 rounded-lg transition-colors"
                  title="Start Investigation"
                >
                  <Eye className="w-4 h-4" />
                </button>
                <button
                  onClick={() => updateCaseStatus(caseItem.id, 'resolved')}
                  className="p-2 text-green-600 hover:bg-green-50 rounded-lg transition-colors"
                  title="Resolve"
                >
                  <CheckCircle className="w-4 h-4" />
                </button>
                <button
                  onClick={() => deleteCase(caseItem.id)}
                  className="p-2 text-red-600 hover:bg-red-50 rounded-lg transition-colors"
                  title="Delete"
                >
                  <Trash2 className="w-4 h-4" />
                </button>
              </div>
            </div>
            
            <h4 className="text-xl font-medium text-gray-900 mb-2">{caseItem.title}</h4>
            <p className="text-gray-600 mb-4">{caseItem.description}</p>
            
            <div className="flex flex-wrap gap-4 mb-4">
              <div className="flex items-center gap-2 text-sm text-gray-500">
                <Clock className="w-4 h-4" />
                Created: {new Date(caseItem.createdAt).toLocaleString()}
              </div>
              <div className="flex items-center gap-2 text-sm text-gray-500">
                <AlertCircle className="w-4 h-4" />
                Assignee: {caseItem.assignee}
              </div>
            </div>
            
            <div className="flex flex-wrap gap-2">
              {caseItem.tags.map((tag, idx) => (
                <span key={idx} className="px-2 py-1 bg-gray-100 text-gray-600 rounded text-xs">
                  #{tag}
                </span>
              ))}
            </div>
          </div>
        ))}
      </div>

      {/* Create Case Modal */}
      {showCreateModal && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg p-6 max-w-lg w-full">
            <h2 className="text-xl font-semibold mb-4">Create New Case</h2>
            
            <div className="space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Title *</label>
                <input
                  type="text"
                  value={newCase.title}
                  onChange={(e) => setNewCase({ ...newCase, title: e.target.value })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                  placeholder="Enter case title"
                />
              </div>
              
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Description *</label>
                <textarea
                  value={newCase.description}
                  onChange={(e) => setNewCase({ ...newCase, description: e.target.value })}
                  rows={4}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                  placeholder="Describe the incident"
                />
              </div>
              
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Severity</label>
                <select
                  value={newCase.severity}
                  onChange={(e) => setNewCase({ ...newCase, severity: e.target.value as any })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                >
                  <option value="low">Low</option>
                  <option value="medium">Medium</option>
                  <option value="high">High</option>
                  <option value="critical">Critical</option>
                </select>
              </div>
              
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">Tags (comma-separated)</label>
                <input
                  type="text"
                  value={newCase.tags}
                  onChange={(e) => setNewCase({ ...newCase, tags: e.target.value })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                  placeholder="security, incident, breach"
                />
              </div>
            </div>
            
            <div className="flex justify-end gap-3 mt-6">
              <button
                onClick={() => setShowCreateModal(false)}
                className="px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={createCase}
                className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
              >
                Create Case
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
