import React, { useState } from 'react'
import { Server, Activity, Wifi, WifiOff, CheckCircle, AlertCircle, Search } from 'lucide-react'

export default function AgentManagement() {
  const [agents] = useState([
    { id: '001', name: 'web-server-01', status: 'active', ip: '192.168.1.10', version: '4.7.0', os: 'Ubuntu 22.04', lastSeen: 'Just now' },
    { id: '002', name: 'db-server-01', status: 'active', ip: '192.168.1.20', version: '4.7.0', os: 'CentOS 8', lastSeen: '2 min ago' },
    { id: '003', name: 'app-server-02', status: 'disconnected', ip: '192.168.1.30', version: '4.6.0', os: 'Ubuntu 20.04', lastSeen: '2 hours ago' },
  ])

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">Agent Management</h1>
        <p className="text-gray-600">Monitor Wazuh security agents</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold">156</div><div>Total Agents</div></div>
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold text-green-600">148</div><div>Active</div></div>
        <div className="bg-white rounded-lg shadow p-6"><div className="text-2xl font-bold text-red-600">8</div><div>Disconnected</div></div>
      </div>

      <div className="bg-white rounded-lg shadow">
        <div className="p-6 border-b"><div className="relative"><Search className="absolute left-3 top-2.5 w-4 h-4 text-gray-400" /><input type="text" placeholder="Search agents..." className="w-full pl-10 pr-4 py-2 border rounded-lg" /></div></div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50"><tr><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Status</th><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Agent Name</th><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">IP</th><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">OS</th><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Version</th><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Last Seen</th></tr></thead>
            <tbody className="divide-y">
              {agents.map((agent) => (
                <tr key={agent.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4">{agent.status === 'active' ? <CheckCircle className="w-5 h-5 text-green-600" /> : <WifiOff className="w-5 h-5 text-red-600" />}</td>
                  <td className="px-6 py-4"><div className="font-medium">{agent.name}</div><div className="text-xs text-gray-500">ID: {agent.id}</div></td>
                  <td className="px-6 py-4 font-mono text-sm">{agent.ip}</td>
                  <td className="px-6 py-4 text-sm">{agent.os}</td>
                  <td className="px-6 py-4 text-sm">v{agent.version}</td>
                  <td className="px-6 py-4 text-sm">{agent.lastSeen}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
