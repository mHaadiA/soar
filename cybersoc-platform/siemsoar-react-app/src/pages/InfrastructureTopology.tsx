import React, { useState } from 'react'
import { Server, Database, Shield, Cloud, HardDrive, Wifi, Activity, CheckCircle, AlertTriangle } from 'lucide-react'

export default function InfrastructureTopology() {
  const [selectedNode, setSelectedNode] = useState(null)

  const nodes = {
    firewall: { name: 'Firewall Cluster', status: 'healthy', ip: '10.0.0.1', metrics: { connections: 12500, load: 45 } },
    loadbalancer: { name: 'Load Balancer', status: 'healthy', ip: '10.0.0.10', metrics: { connections: 8500, load: 30 } },
    web1: { name: 'Web Server 01', status: 'healthy', ip: '10.0.1.10', metrics: { cpu: 65, memory: 70 } },
    web2: { name: 'Web Server 02', status: 'warning', ip: '10.0.1.11', metrics: { cpu: 85, memory: 80 } },
    app: { name: 'App Server', status: 'healthy', ip: '10.0.2.10', metrics: { cpu: 55, memory: 65 } },
    db: { name: 'Database', status: 'healthy', ip: '10.0.3.10', metrics: { cpu: 40, memory: 75 } },
  }

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">Infrastructure Topology & Digital Twin</h1>
        <p className="text-gray-600">Real-time infrastructure visualization and monitoring</p>
      </div>

      {/* Topology Visualization */}
      <div className="bg-gradient-to-br from-gray-50 to-gray-100 rounded-lg shadow-lg p-8 mb-8 overflow-x-auto">
        <div className="min-w-[800px]">
          {/* Layer 1: Perimeter */}
          <div className="mb-8 text-center">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">🌐 PERIMETER LAYER</h3>
            <div className="flex justify-center gap-8">
              <div className="bg-white p-4 rounded-lg shadow border-2 border-green-500 cursor-pointer hover:shadow-lg">
                <Shield className="w-12 h-12 text-green-600 mx-auto" />
                <div className="mt-2 font-medium">{nodes.firewall.name}</div>
                <div className="text-xs text-gray-500">{nodes.firewall.ip}</div>
                <CheckCircle className="w-4 h-4 text-green-600 mx-auto mt-1" />
              </div>
            </div>
          </div>

          <div className="text-center mb-4 text-gray-400 text-sm">↓ Load Balancing ↓</div>

          {/* Layer 2: Distribution */}
          <div className="mb-8 text-center">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">⚖️ DISTRIBUTION LAYER</h3>
            <div className="flex justify-center gap-8">
              <div className="bg-white p-4 rounded-lg shadow border-2 border-green-500">
                <Wifi className="w-12 h-12 text-blue-600 mx-auto" />
                <div className="mt-2 font-medium">{nodes.loadbalancer.name}</div>
                <div className="text-xs text-gray-500">{nodes.loadbalancer.ip}</div>
                <div className="text-xs mt-1">Connections: {nodes.loadbalancer.metrics.connections}</div>
              </div>
            </div>
          </div>

          <div className="text-center mb-4 text-gray-400 text-sm">↓ Application Layer ↓</div>

          {/* Layer 3: Application */}
          <div className="mb-8 text-center">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">💻 APPLICATION LAYER</h3>
            <div className="flex justify-center gap-8 flex-wrap">
              {[nodes.web1, nodes.web2, nodes.app].map((node, idx) => (
                <div key={idx} className={`bg-white p-4 rounded-lg shadow border-2 ${node.status === 'healthy' ? 'border-green-500' : 'border-yellow-500'}`}>
                  <Server className={`w-12 h-12 ${node.status === 'healthy' ? 'text-green-600' : 'text-yellow-600'} mx-auto`} />
                  <div className="mt-2 font-medium">{node.name}</div>
                  <div className="text-xs text-gray-500">{node.ip}</div>
                  {node.metrics.cpu && <div className="text-xs mt-1">CPU: {node.metrics.cpu}% | RAM: {node.metrics.memory}%</div>}
                  {node.status === 'warning' && <AlertTriangle className="w-4 h-4 text-yellow-600 mx-auto mt-1" />}
                  {node.status === 'healthy' && <CheckCircle className="w-4 h-4 text-green-600 mx-auto mt-1" />}
                </div>
              ))}
            </div>
          </div>

          <div className="text-center mb-4 text-gray-400 text-sm">↓ Data Layer ↓</div>

          {/* Layer 4: Data */}
          <div className="text-center">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">🗄️ DATA LAYER</h3>
            <div className="flex justify-center gap-8">
              <div className="bg-white p-4 rounded-lg shadow border-2 border-green-500">
                <Database className="w-12 h-12 text-purple-600 mx-auto" />
                <div className="mt-2 font-medium">{nodes.db.name}</div>
                <div className="text-xs text-gray-500">{nodes.db.ip}</div>
                <div className="text-xs mt-1">CPU: {nodes.db.metrics.cpu}% | RAM: {nodes.db.metrics.memory}%</div>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Health Summary */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div className="bg-green-50 rounded-lg p-4 text-center">
          <div className="text-2xl font-bold text-green-600">5</div>
          <div className="text-sm text-gray-600">Healthy Nodes</div>
        </div>
        <div className="bg-yellow-50 rounded-lg p-4 text-center">
          <div className="text-2xl font-bold text-yellow-600">1</div>
          <div className="text-sm text-gray-600">Warning Nodes</div>
        </div>
        <div className="bg-blue-50 rounded-lg p-4 text-center">
          <div className="text-2xl font-bold text-blue-600">99.5%</div>
          <div className="text-sm text-gray-600">Uptime (30d)</div>
        </div>
      </div>
    </div>
  )
}
