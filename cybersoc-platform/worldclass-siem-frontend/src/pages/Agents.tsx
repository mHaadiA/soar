import React, { useState, useEffect } from 'react';
import { 
  Server, 
  Activity, 
  Wifi, 
  WifiOff, 
  Shield, 
  AlertCircle, 
  CheckCircle, 
  Search,
  Filter,
  Plus,
  Trash2,
  RefreshCw,
  HardDrive,
  Cpu,
  Clock,
  ChevronRight
} from 'lucide-react';
import { getAgents } from '../services/wazuh-api';
import toast from 'react-hot-toast';

interface Agent {
  id: string;
  name: string;
  status: 'active' | 'disconnected' | 'never_connected';
  ip: string;
  version: string;
  lastKeepAlive: string;
  os: string;
  cpu?: number;
  memory?: number;
  group?: string[];
}

const mockAgents: Agent[] = [
  { 
    id: '001', 
    name: 'web-server-01', 
    status: 'active', 
    ip: '192.168.1.10', 
    version: '4.7.0', 
    lastKeepAlive: new Date().toISOString(), 
    os: 'Ubuntu 22.04 LTS',
    cpu: 15,
    memory: 45,
    group: ['web', 'production']
  },
  { 
    id: '002', 
    name: 'db-server-01', 
    status: 'active', 
    ip: '192.168.1.20', 
    version: '4.7.0', 
    lastKeepAlive: new Date().toISOString(), 
    os: 'CentOS Stream 8',
    cpu: 8,
    memory: 62,
    group: ['database', 'production']
  },
  { 
    id: '003', 
    name: 'app-server-02', 
    status: 'disconnected', 
    ip: '192.168.1.30', 
    version: '4.6.0', 
    lastKeepAlive: new Date(Date.now() - 2 * 3600000).toISOString(), 
    os: 'Ubuntu 20.04 LTS',
    cpu: 0,
    memory: 0,
    group: ['app', 'production']
  },
  { 
    id: '004', 
    name: 'workstation-05', 
    status: 'active', 
    ip: '192.168.1.100', 
    version: '4.7.0', 
    lastKeepAlive: new Date().toISOString(), 
    os: 'Windows 10 Pro',
    cpu: 25,
    memory: 78,
    group: ['workstation', 'users']
  },
  { 
    id: '005', 
    name: 'firewall-01', 
    status: 'active', 
    ip: '192.168.1.1', 
    version: '4.7.0', 
    lastKeepAlive: new Date().toISOString(), 
    os: 'pfSense',
    cpu: 5,
    memory: 30,
    group: ['network', 'security']
  },
];

export default function Agents() {
  const [agents, setAgents] = useState<Agent[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterStatus, setFilterStatus] = useState('all');
  const [selectedAgent, setSelectedAgent] = useState<Agent | null>(null);

  useEffect(() => {
    fetchAgents();
    const interval = setInterval(fetchAgents, 30000);
    return () => clearInterval(interval);
  }, []);

  const fetchAgents = async () => {
    try {
      const response = await getAgents();
      if (response.data?.affected_items && response.data.affected_items.length > 0) {
        const formattedAgents = response.data.affected_items.map((agent: any) => ({
          id: agent.id,
          name: agent.name,
          status: agent.status,
          ip: agent.ip || 'Unknown',
          version: agent.version,
          lastKeepAlive: agent.lastKeepAlive,
          os: agent.os?.name || 'Unknown',
          group: agent.group || ['default']
        }));
        setAgents(formattedAgents);
      } else {
        setAgents(mockAgents);
        toast.success('Showing demo agent data');
      }
    } catch (error) {
      console.error('Error fetching agents:', error);
      setAgents(mockAgents);
      toast('Using demo agent data', { icon: '📡' });
    } finally {
      setLoading(false);
    }
  };

  const getStatusIcon = (status: string) => {
    switch (status) {
      case 'active': return <CheckCircle className="w-5 h-5 text-green-600" />;
      case 'disconnected': return <WifiOff className="w-5 h-5 text-red-600" />;
      default: return <AlertCircle className="w-5 h-5 text-yellow-600" />;
    }
  };

  const getStatusBadge = (status: string) => {
    switch (status) {
      case 'active': return 'bg-green-100 text-green-800';
      case 'disconnected': return 'bg-red-100 text-red-800';
      default: return 'bg-yellow-100 text-yellow-800';
    }
  };

  const filteredAgents = agents.filter(agent => {
    const matchesSearch = agent.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
                         agent.ip.includes(searchTerm) ||
                         agent.os.toLowerCase().includes(searchTerm.toLowerCase());
    const matchesStatus = filterStatus === 'all' || agent.status === filterStatus;
    return matchesSearch && matchesStatus;
  });

  const stats = {
    total: agents.length,
    active: agents.filter(a => a.status === 'active').length,
    disconnected: agents.filter(a => a.status === 'disconnected').length,
    coverage: agents.length > 0 ? Math.round((agents.filter(a => a.status === 'active').length / agents.length) * 100) : 0
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
          <p className="mt-4 text-gray-600">Loading agents...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="p-6">
      {/* Header */}
      <div className="mb-8">
        <div className="flex justify-between items-center">
          <div>
            <h1 className="text-2xl font-semibold text-gray-900">Agent Management</h1>
            <p className="text-gray-600 mt-1">Monitor and manage Wazuh security agents</p>
          </div>
          <button 
            onClick={fetchAgents}
            className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
          >
            <RefreshCw className="w-4 h-4" />
            Refresh
          </button>
        </div>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Total Agents</p>
              <p className="text-2xl font-bold mt-2">{stats.total}</p>
            </div>
            <Server className="w-8 h-8 text-blue-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Active Agents</p>
              <p className="text-2xl font-bold mt-2 text-green-600">{stats.active}</p>
            </div>
            <Wifi className="w-8 h-8 text-green-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Disconnected</p>
              <p className="text-2xl font-bold mt-2 text-red-600">{stats.disconnected}</p>
            </div>
            <WifiOff className="w-8 h-8 text-red-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Coverage</p>
              <p className="text-2xl font-bold mt-2">{stats.coverage}%</p>
            </div>
            <Shield className="w-8 h-8 text-purple-600" />
          </div>
        </div>
      </div>

      {/* Filters */}
      <div className="bg-white rounded-lg shadow p-4 mb-6">
        <div className="flex flex-wrap gap-4">
          <div className="flex-1 min-w-[200px]">
            <div className="relative">
              <Search className="absolute left-3 top-2.5 w-5 h-5 text-gray-400" />
              <input
                type="text"
                placeholder="Search by name, IP, or OS..."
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
            <option value="active">Active</option>
            <option value="disconnected">Disconnected</option>
          </select>
        </div>
      </div>

      {/* Agents Table */}
      <div className="bg-white rounded-lg shadow overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Status</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Agent Name</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">IP Address</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">OS</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Version</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Groups</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Last Seen</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              {filteredAgents.map((agent) => (
                <tr key={agent.id} className="hover:bg-gray-50 transition-colors">
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      {getStatusIcon(agent.status)}
                      <span className={`text-xs px-2 py-1 rounded ${getStatusBadge(agent.status)}`}>
                        {agent.status}
                      </span>
                    </div>
                  </td>
                  <td className="px-6 py-4">
                    <div className="font-medium text-gray-900">{agent.name}</div>
                    <div className="text-xs text-gray-500">ID: {agent.id}</div>
                  </td>
                  <td className="px-6 py-4 text-sm font-mono">{agent.ip}</td>
                  <td className="px-6 py-4 text-sm">{agent.os}</td>
                  <td className="px-6 py-4 text-sm">v{agent.version}</td>
                  <td className="px-6 py-4">
                    <div className="flex gap-1">
                      {agent.group?.slice(0, 2).map((g, idx) => (
                        <span key={idx} className="px-2 py-0.5 bg-gray-100 rounded text-xs">{g}</span>
                      ))}
                      {agent.group && agent.group.length > 2 && (
                        <span className="text-xs text-gray-500">+{agent.group.length - 2}</span>
                      )}
                    </div>
                  </td>
                  <td className="px-6 py-4 text-sm">
                    {new Date(agent.lastKeepAlive).toLocaleString()}
                  </td>
                  <td className="px-6 py-4">
                    <button 
                      onClick={() => setSelectedAgent(agent)}
                      className="text-blue-600 hover:text-blue-800 font-medium text-sm flex items-center gap-1"
                    >
                      Details <ChevronRight className="w-4 h-4" />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Agent Details Modal */}
      {selectedAgent && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg p-6 max-w-md w-full">
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-xl font-semibold">{selectedAgent.name}</h2>
              <button onClick={() => setSelectedAgent(null)} className="text-gray-500 hover:text-gray-700 text-2xl">
                ×
              </button>
            </div>
            <div className="space-y-3">
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Agent ID:</span>
                <span className="font-mono">{selectedAgent.id}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Status:</span>
                <span className={`px-2 py-0.5 rounded text-sm ${getStatusBadge(selectedAgent.status)}`}>
                  {selectedAgent.status}
                </span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">IP Address:</span>
                <span className="font-mono">{selectedAgent.ip}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Operating System:</span>
                <span>{selectedAgent.os}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Wazuh Version:</span>
                <span>v{selectedAgent.version}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Last Keep Alive:</span>
                <span>{new Date(selectedAgent.lastKeepAlive).toLocaleString()}</span>
              </div>
              {selectedAgent.cpu && (
                <div className="py-2 border-b">
                  <div className="flex justify-between mb-1">
                    <span className="text-gray-500">CPU Usage:</span>
                    <span>{selectedAgent.cpu}%</span>
                  </div>
                  <div className="w-full bg-gray-200 rounded-full h-2">
                    <div className="bg-blue-600 rounded-full h-2" style={{ width: `${selectedAgent.cpu}%` }} />
                  </div>
                </div>
              )}
              {selectedAgent.memory && (
                <div className="py-2">
                  <div className="flex justify-between mb-1">
                    <span className="text-gray-500">Memory Usage:</span>
                    <span>{selectedAgent.memory}%</span>
                  </div>
                  <div className="w-full bg-gray-200 rounded-full h-2">
                    <div className="bg-green-600 rounded-full h-2" style={{ width: `${selectedAgent.memory}%` }} />
                  </div>
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
