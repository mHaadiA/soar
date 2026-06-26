import React, { useState } from 'react';
import { 
  Server, 
  Database, 
  Globe, 
  Shield, 
  Wifi, 
  Cloud,
  HardDrive,
  Cpu,
  Activity,
  AlertTriangle,
  CheckCircle
} from 'lucide-react';

interface Node {
  id: string;
  name: string;
  type: 'server' | 'database' | 'firewall' | 'loadbalancer' | 'storage' | 'cloud';
  status: 'healthy' | 'warning' | 'critical';
  ip: string;
  metrics?: {
    cpu: number;
    memory: number;
    connections: number;
  };
}

interface Connection {
  from: string;
  to: string;
  type: 'https' | 'database' | 'api' | 'replication';
  status: 'active' | 'degraded' | 'down';
}

export default function InfrastructureTopology() {
  const [nodes, setNodes] = useState<Node[]>([
    { id: 'fw-1', name: 'Firewall Cluster', type: 'firewall', status: 'healthy', ip: '10.0.0.1', metrics: { cpu: 45, memory: 60, connections: 12500 } },
    { id: 'lb-1', name: 'Load Balancer', type: 'loadbalancer', status: 'healthy', ip: '10.0.0.10', metrics: { cpu: 30, memory: 40, connections: 8500 } },
    { id: 'web-1', name: 'Web Server 01', type: 'server', status: 'healthy', ip: '10.0.1.10', metrics: { cpu: 65, memory: 70, connections: 3200 } },
    { id: 'web-2', name: 'Web Server 02', type: 'server', status: 'warning', ip: '10.0.1.11', metrics: { cpu: 85, memory: 80, connections: 3400 } },
    { id: 'app-1', name: 'App Server', type: 'server', status: 'healthy', ip: '10.0.2.10', metrics: { cpu: 55, memory: 65, connections: 2100 } },
    { id: 'db-1', name: 'Primary Database', type: 'database', status: 'healthy', ip: '10.0.3.10', metrics: { cpu: 40, memory: 75, connections: 450 } },
    { id: 'db-2', name: 'Replica DB', type: 'database', status: 'healthy', ip: '10.0.3.11', metrics: { cpu: 35, memory: 70, connections: 350 } },
    { id: 'storage-1', name: 'SAN Storage', type: 'storage', status: 'warning', ip: '10.0.4.10', metrics: { cpu: 20, memory: 85, connections: 120 } },
    { id: 'cloud-1', name: 'Cloud Backup', type: 'cloud', status: 'healthy', ip: 'AWS Region', metrics: { cpu: 10, memory: 50, connections: 80 } },
  ]);

  const [connections, setConnections] = useState<Connection[]>([
    { from: 'fw-1', to: 'lb-1', type: 'https', status: 'active' },
    { from: 'lb-1', to: 'web-1', type: 'https', status: 'active' },
    { from: 'lb-1', to: 'web-2', type: 'https', status: 'active' },
    { from: 'web-1', to: 'app-1', type: 'api', status: 'active' },
    { from: 'web-2', to: 'app-1', type: 'api', status: 'degraded' },
    { from: 'app-1', to: 'db-1', type: 'database', status: 'active' },
    { from: 'db-1', to: 'db-2', type: 'replication', status: 'active' },
    { from: 'db-1', to: 'storage-1', type: 'database', status: 'active' },
    { from: 'storage-1', to: 'cloud-1', type: 'api', status: 'active' },
  ]);

  const [selectedNode, setSelectedNode] = useState<Node | null>(null);

  const getNodeIcon = (type: string) => {
    switch(type) {
      case 'server': return <Server className="w-8 h-8" />;
      case 'database': return <Database className="w-8 h-8" />;
      case 'firewall': return <Shield className="w-8 h-8" />;
      case 'loadbalancer': return <Globe className="w-8 h-8" />;
      case 'storage': return <HardDrive className="w-8 h-8" />;
      case 'cloud': return <Cloud className="w-8 h-8" />;
      default: return <Cpu className="w-8 h-8" />;
    }
  };

  const getStatusColor = (status: string) => {
    switch(status) {
      case 'healthy': return 'border-green-500 bg-green-50';
      case 'warning': return 'border-yellow-500 bg-yellow-50';
      case 'critical': return 'border-red-500 bg-red-50';
      default: return 'border-gray-300 bg-gray-50';
    }
  };

  const getStatusIcon = (status: string) => {
    switch(status) {
      case 'healthy': return <CheckCircle className="w-5 h-5 text-green-600" />;
      case 'warning': return <AlertTriangle className="w-5 h-5 text-yellow-600" />;
      case 'critical': return <AlertTriangle className="w-5 h-5 text-red-600" />;
      default: return <Activity className="w-5 h-5 text-gray-600" />;
    }
  };

  // Group nodes by layer
  const perimeterNodes = nodes.filter(n => n.type === 'firewall');
  const distributionNodes = nodes.filter(n => n.type === 'loadbalancer');
  const applicationNodes = nodes.filter(n => n.type === 'server' || n.type === 'database');
  const storageNodes = nodes.filter(n => n.type === 'storage' || n.type === 'cloud');

  return (
    <div className="p-6">
      <div className="mb-8">
        <h1 className="text-2xl font-semibold text-gray-900">Infrastructure Topology & Digital Twin</h1>
        <p className="text-gray-600 mt-1">Real-time infrastructure visualization and digital twin monitoring</p>
      </div>

      {/* Topology Visualization */}
      <div className="bg-gradient-to-br from-gray-50 to-gray-100 rounded-lg shadow-lg p-8 mb-8 overflow-x-auto">
        <div className="min-w-[800px]">
          {/* Layer 1: Perimeter */}
          <div className="mb-8">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">PERIMETER LAYER</h3>
            <div className="flex justify-center gap-8">
              {perimeterNodes.map(node => (
                <div
                  key={node.id}
                  onClick={() => setSelectedNode(node)}
                  className={`cursor-pointer p-4 rounded-lg border-2 ${getStatusColor(node.status)} transition-all hover:scale-105`}
                >
                  <div className="text-center">
                    {getNodeIcon(node.type)}
                    <div className="mt-2 font-medium text-sm">{node.name}</div>
                    <div className="text-xs text-gray-500 mt-1">{node.ip}</div>
                    {getStatusIcon(node.status)}
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Connection Line */}
          <div className="text-center mb-4">
            <div className="inline-block px-4 py-1 bg-gray-200 rounded-full text-xs text-gray-600">
              ↓ Load Balancing ↓
            </div>
          </div>

          {/* Layer 2: Distribution */}
          <div className="mb-8">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">DISTRIBUTION LAYER</h3>
            <div className="flex justify-center gap-8">
              {distributionNodes.map(node => (
                <div
                  key={node.id}
                  onClick={() => setSelectedNode(node)}
                  className={`cursor-pointer p-4 rounded-lg border-2 ${getStatusColor(node.status)} transition-all hover:scale-105`}
                >
                  <div className="text-center">
                    {getNodeIcon(node.type)}
                    <div className="mt-2 font-medium text-sm">{node.name}</div>
                    <div className="text-xs text-gray-500 mt-1">{node.ip}</div>
                    {getStatusIcon(node.status)}
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Connection Line */}
          <div className="text-center mb-4">
            <div className="inline-block px-4 py-1 bg-gray-200 rounded-full text-xs text-gray-600">
              ↓ Application Layer ↓
            </div>
          </div>

          {/* Layer 3: Application */}
          <div className="mb-8">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">APPLICATION LAYER</h3>
            <div className="flex justify-center gap-8 flex-wrap">
              {applicationNodes.map(node => (
                <div
                  key={node.id}
                  onClick={() => setSelectedNode(node)}
                  className={`cursor-pointer p-4 rounded-lg border-2 ${getStatusColor(node.status)} transition-all hover:scale-105`}
                >
                  <div className="text-center">
                    {getNodeIcon(node.type)}
                    <div className="mt-2 font-medium text-sm">{node.name}</div>
                    <div className="text-xs text-gray-500 mt-1">{node.ip}</div>
                    {getStatusIcon(node.status)}
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Connection Line */}
          <div className="text-center mb-4">
            <div className="inline-block px-4 py-1 bg-gray-200 rounded-full text-xs text-gray-600">
              ↓ Storage Layer ↓
            </div>
          </div>

          {/* Layer 4: Storage */}
          <div className="mb-8">
            <h3 className="text-sm font-semibold text-gray-500 mb-4">STORAGE LAYER</h3>
            <div className="flex justify-center gap-8">
              {storageNodes.map(node => (
                <div
                  key={node.id}
                  onClick={() => setSelectedNode(node)}
                  className={`cursor-pointer p-4 rounded-lg border-2 ${getStatusColor(node.status)} transition-all hover:scale-105`}
                >
                  <div className="text-center">
                    {getNodeIcon(node.type)}
                    <div className="mt-2 font-medium text-sm">{node.name}</div>
                    <div className="text-xs text-gray-500 mt-1">{node.ip}</div>
                    {getStatusIcon(node.status)}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* Node Details Modal */}
      {selectedNode && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg p-6 max-w-md w-full">
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-xl font-semibold">{selectedNode.name} - Digital Twin</h2>
              <button onClick={() => setSelectedNode(null)} className="text-gray-500 hover:text-gray-700 text-2xl">×</button>
            </div>
            <div className="space-y-3">
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Type:</span>
                <span className="capitalize">{selectedNode.type}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">IP Address:</span>
                <span className="font-mono">{selectedNode.ip}</span>
              </div>
              <div className="flex justify-between py-2 border-b">
                <span className="text-gray-500">Status:</span>
                <span className={`capitalize font-semibold ${
                  selectedNode.status === 'healthy' ? 'text-green-600' :
                  selectedNode.status === 'warning' ? 'text-yellow-600' : 'text-red-600'
                }`}>{selectedNode.status}</span>
              </div>
              {selectedNode.metrics && (
                <>
                  <div className="py-2 border-b">
                    <div className="flex justify-between mb-1">
                      <span className="text-gray-500">CPU Usage:</span>
                      <span>{selectedNode.metrics.cpu}%</span>
                    </div>
                    <div className="w-full bg-gray-200 rounded-full h-2">
                      <div className="bg-blue-600 rounded-full h-2" style={{ width: `${selectedNode.metrics.cpu}%` }}></div>
                    </div>
                  </div>
                  <div className="py-2 border-b">
                    <div className="flex justify-between mb-1">
                      <span className="text-gray-500">Memory Usage:</span>
                      <span>{selectedNode.metrics.memory}%</span>
                    </div>
                    <div className="w-full bg-gray-200 rounded-full h-2">
                      <div className="bg-green-600 rounded-full h-2" style={{ width: `${selectedNode.metrics.memory}%` }}></div>
                    </div>
                  </div>
                  <div className="flex justify-between py-2">
                    <span className="text-gray-500">Active Connections:</span>
                    <span>{selectedNode.metrics.connections}</span>
                  </div>
                </>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Connection Status Summary */}
      <div className="bg-white rounded-lg shadow p-6">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <Wifi className="w-5 h-5 text-blue-600" />
          Connection Health
        </h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div className="text-center p-3 bg-green-50 rounded-lg">
            <div className="text-2xl font-bold text-green-600">{connections.filter(c => c.status === 'active').length}</div>
            <div className="text-sm text-gray-600">Active Connections</div>
          </div>
          <div className="text-center p-3 bg-yellow-50 rounded-lg">
            <div className="text-2xl font-bold text-yellow-600">{connections.filter(c => c.status === 'degraded').length}</div>
            <div className="text-sm text-gray-600">Degraded Connections</div>
          </div>
          <div className="text-center p-3 bg-red-50 rounded-lg">
            <div className="text-2xl font-bold text-red-600">{connections.filter(c => c.status === 'down').length}</div>
            <div className="text-sm text-gray-600">Down Connections</div>
          </div>
        </div>
      </div>
    </div>
  );
}
