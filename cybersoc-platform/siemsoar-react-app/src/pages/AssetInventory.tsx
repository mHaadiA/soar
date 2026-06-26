import React, { useState } from 'react'
import { Package, Server, Laptop, Smartphone, Printer, Search, Plus, Edit, Trash2 } from 'lucide-react'

export default function AssetInventory() {
  const [assets] = useState([
    { id: 'AST-001', name: 'Production DB Server', type: 'server', ip: '10.0.3.10', location: 'Data Center A', owner: 'IT Dept', status: 'active', criticality: 'critical' },
    { id: 'AST-002', name: 'Web Server Cluster', type: 'server', ip: '10.0.1.10', location: 'Cloud', owner: 'Engineering', status: 'active', criticality: 'high' },
    { id: 'AST-003', name: 'John Workstation', type: 'workstation', ip: '192.168.1.100', location: 'Floor 2', owner: 'John Doe', status: 'active', criticality: 'medium' },
    { id: 'AST-004', name: 'Core Switch', type: 'network', ip: '10.0.0.1', location: 'Data Center A', owner: 'Network', status: 'active', criticality: 'critical' },
  ])

  const getTypeIcon = (type) => {
    switch(type) {
      case 'server': return <Server className="w-5 h-5" />;
      case 'workstation': return <Laptop className="w-5 h-5" />;
      default: return <Package className="w-5 h-5" />;
    }
  }

  return (
    <div className="p-6">
      <div className="mb-6 flex justify-between items-center">
        <div>
          <h1 className="text-2xl font-bold text-gray-800">Asset & Inventory Management</h1>
          <p className="text-gray-600">Complete visibility of all digital assets</p>
        </div>
        <button className="bg-blue-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-blue-700">
          <Plus className="w-4 h-4" />
          Add Asset
        </button>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold">342</div><div className="text-sm text-gray-600">Total Assets</div></div>
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold text-green-600">312</div><div className="text-sm text-gray-600">Active</div></div>
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold text-red-600">12</div><div className="text-sm text-gray-600">Critical Assets</div></div>
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold text-yellow-600">8</div><div className="text-sm text-gray-600">In Maintenance</div></div>
      </div>

      {/* Assets Table */}
      <div className="bg-white rounded-lg shadow">
        <div className="p-6 border-b">
          <div className="flex gap-4">
            <div className="flex-1 relative">
              <Search className="absolute left-3 top-2.5 w-4 h-4 text-gray-400" />
              <input type="text" placeholder="Search assets..." className="w-full pl-10 pr-4 py-2 border rounded-lg" />
            </div>
          </div>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Type</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Asset Name</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">IP</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Location</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Criticality</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Status</th>
              </tr></thead>
            <tbody className="divide-y">
              {assets.map((asset) => (
                <tr key={asset.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4"><div className="flex items-center gap-2">{getTypeIcon(asset.type)}<span className="capitalize">{asset.type}</span></div></td>
                  <td className="px-6 py-4"><div className="font-medium">{asset.name}</div><div className="text-xs text-gray-500">{asset.id}</div></td>
                  <td className="px-6 py-4 font-mono text-sm">{asset.ip}</td>
                  <td className="px-6 py-4">{asset.location}</td>
                  <td className="px-6 py-4"><span className={`px-2 py-1 rounded text-xs font-semibold ${asset.criticality === 'critical' ? 'bg-red-100 text-red-800' : 'bg-orange-100 text-orange-800'}`}>{asset.criticality}</span></td>
                  <td className="px-6 py-4"><span className="px-2 py-1 bg-green-100 text-green-800 rounded text-xs">{asset.status}</span></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
