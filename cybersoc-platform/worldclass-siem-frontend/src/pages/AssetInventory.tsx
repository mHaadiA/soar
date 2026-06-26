import React, { useState } from 'react';
import { 
  Package, 
  Search, 
  Filter, 
  Plus, 
  Edit, 
  Trash2,
  Server,
  Laptop,
  Smartphone,
  Printer,
  Wifi,
  Clock,
  AlertCircle,
  CheckCircle
} from 'lucide-react';

interface Asset {
  id: string;
  name: string;
  type: 'server' | 'workstation' | 'network' | 'mobile' | 'printer';
  ip: string;
  location: string;
  department: string;
  owner: string;
  status: 'active' | 'maintenance' | 'decommissioned';
  lastScan: string;
  criticality: 'critical' | 'high' | 'medium' | 'low';
}

const mockAssets: Asset[] = [
  { id: 'AST-001', name: 'Production DB Server', type: 'server', ip: '10.0.3.10', location: 'Data Center A', department: 'IT', owner: 'John Doe', status: 'active', lastScan: '2024-02-15', criticality: 'critical' },
  { id: 'AST-002', name: 'Web Server Cluster', type: 'server', ip: '10.0.1.10', location: 'Cloud', department: 'Engineering', owner: 'Jane Smith', status: 'active', lastScan: '2024-02-15', criticality: 'high' },
  { id: 'AST-003', name: 'John Workstation', type: 'workstation', ip: '192.168.1.100', location: 'Floor 2', department: 'Sales', owner: 'John Doe', status: 'active', lastScan: '2024-02-14', criticality: 'medium' },
  { id: 'AST-004', name: 'Core Switch', type: 'network', ip: '10.0.0.1', location: 'Data Center A', department: 'Network', owner: 'Mike Johnson', status: 'active', lastScan: '2024-02-15', criticality: 'critical' },
  { id: 'AST-005', name: 'Marketing Laptop', type: 'workstation', ip: '192.168.1.150', location: 'Floor 3', department: 'Marketing', owner: 'Sarah Wilson', status: 'maintenance', lastScan: '2024-02-10', criticality: 'low' },
];

export default function AssetInventory() {
  const [assets, setAssets] = useState<Asset[]>(mockAssets);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterType, setFilterType] = useState('all');
  const [showAddModal, setShowAddModal] = useState(false);

  const getTypeIcon = (type: string) => {
    switch(type) {
      case 'server': return <Server className="w-5 h-5" />;
      case 'workstation': return <Laptop className="w-5 h-5" />;
      case 'mobile': return <Smartphone className="w-5 h-5" />;
      case 'printer': return <Printer className="w-5 h-5" />;
      default: return <Wifi className="w-5 h-5" />;
    }
  };

  const getStatusColor = (status: string) => {
    switch(status) {
      case 'active': return 'bg-green-100 text-green-800';
      case 'maintenance': return 'bg-yellow-100 text-yellow-800';
      default: return 'bg-gray-100 text-gray-800';
    }
  };

  const getCriticalityColor = (criticality: string) => {
    switch(criticality) {
      case 'critical': return 'bg-red-100 text-red-800';
      case 'high': return 'bg-orange-100 text-orange-800';
      case 'medium': return 'bg-yellow-100 text-yellow-800';
      default: return 'bg-blue-100 text-blue-800';
    }
  };

  const filteredAssets = assets.filter(asset => {
    const matchesSearch = asset.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
                         asset.ip.includes(searchTerm) ||
                         asset.owner.toLowerCase().includes(searchTerm.toLowerCase());
    const matchesType = filterType === 'all' || asset.type === filterType;
    return matchesSearch && matchesType;
  });

  const stats = {
    total: assets.length,
    active: assets.filter(a => a.status === 'active').length,
    critical: assets.filter(a => a.criticality === 'critical').length,
    maintenance: assets.filter(a => a.status === 'maintenance').length
  };

  return (
    <div className="p-6">
      <div className="mb-8">
        <div className="flex justify-between items-center">
          <div>
            <h1 className="text-2xl font-semibold text-gray-900">Asset & Inventory Management</h1>
            <p className="text-gray-600 mt-1">Complete visibility of all digital assets and their security posture</p>
          </div>
          <button 
            onClick={() => setShowAddModal(true)}
            className="bg-blue-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-blue-700"
          >
            <Plus className="w-4 h-4" />
            Add Asset
          </button>
        </div>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Total Assets</p>
              <p className="text-2xl font-bold mt-2">{stats.total}</p>
            </div>
            <Package className="w-8 h-8 text-blue-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Active Assets</p>
              <p className="text-2xl font-bold mt-2 text-green-600">{stats.active}</p>
            </div>
            <CheckCircle className="w-8 h-8 text-green-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Critical Assets</p>
              <p className="text-2xl font-bold mt-2 text-red-600">{stats.critical}</p>
            </div>
            <AlertCircle className="w-8 h-8 text-red-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">In Maintenance</p>
              <p className="text-2xl font-bold mt-2 text-yellow-600">{stats.maintenance}</p>
            </div>
            <Clock className="w-8 h-8 text-yellow-600" />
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
                placeholder="Search assets..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
            </div>
          </div>
          <select
            value={filterType}
            onChange={(e) => setFilterType(e.target.value)}
            className="px-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="all">All Types</option>
            <option value="server">Servers</option>
            <option value="workstation">Workstations</option>
            <option value="network">Network</option>
            <option value="mobile">Mobile</option>
          </select>
        </div>
      </div>

      {/* Assets Table */}
      <div className="bg-white rounded-lg shadow overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Asset Name</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">IP</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Location</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Department</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Criticality</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Status</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Last Scan</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              {filteredAssets.map((asset) => (
                <tr key={asset.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      {getTypeIcon(asset.type)}
                      <span className="capitalize text-sm">{asset.type}</span>
                    </div>
                   </td>
                  <td className="px-6 py-4">
                    <div className="font-medium text-gray-900">{asset.name}</div>
                    <div className="text-xs text-gray-500">{asset.id}</div>
                  </td>
                  <td className="px-6 py-4 font-mono text-sm">{asset.ip}</td>
                  <td className="px-6 py-4 text-sm">{asset.location}</td>
                  <td className="px-6 py-4 text-sm">{asset.department}</td>
                  <td className="px-6 py-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${getCriticalityColor(asset.criticality)}`}>
                      {asset.criticality.toUpperCase()}
                    </span>
                  </td>
                  <td className="px-6 py-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${getStatusColor(asset.status)}`}>
                      {asset.status}
                    </span>
                  </td>
                  <td className="px-6 py-4 text-sm">{asset.lastScan}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
