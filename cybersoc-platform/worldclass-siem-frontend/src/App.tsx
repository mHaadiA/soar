import React, { useState, useEffect } from 'react'
import { Shield, Activity, AlertTriangle, Server, Globe, Package, Bug, Target, Network, FileText, Settings, Users, Zap, Cpu, Database, BarChart3, Bell, CheckCircle, XCircle } from 'lucide-react'

// Mock real-time data
const mockAlerts = [
  { id: 1, severity: 'critical', message: 'SSH Brute Force Attack Detected', source: '192.168.1.100', time: 'Just now' },
  { id: 2, severity: 'high', message: 'Malware Signature Match', source: '10.0.0.50', time: '2 min ago' },
  { id: 3, severity: 'medium', message: 'Failed Login Attempts', source: '45.33.22.11', time: '5 min ago' },
]

function App() {
  const [selectedTab, setSelectedTab] = useState('dashboard')
  const [realtimeAlerts, setRealtimeAlerts] = useState(mockAlerts)

  // Simulate real-time alerts
  useEffect(() => {
    const interval = setInterval(() => {
      const newAlert = {
        id: Date.now(),
        severity: ['critical', 'high', 'medium'][Math.floor(Math.random() * 3)],
        message: `New security event detected`,
        source: `${Math.floor(Math.random() * 255)}.${Math.floor(Math.random() * 255)}.${Math.floor(Math.random() * 255)}.${Math.floor(Math.random() * 255)}`,
        time: 'Just now'
      }
      setRealtimeAlerts(prev => [newAlert, ...prev].slice(0, 10))
    }, 10000)
    return () => clearInterval(interval)
  }, [])

  const modules = {
    dashboard: { name: 'Dashboard', icon: Activity },
    soc: { name: 'SOC Command Center', icon: Shield },
    attack: { name: 'Global Attack Map', icon: Globe },
    threat: { name: 'Threat Intelligence', icon: Target },
    topology: { name: 'Infrastructure Topology', icon: Network },
    assets: { name: 'Asset Inventory', icon: Package },
    vulns: { name: 'Vulnerability Management', icon: Bug },
    agents: { name: 'Agent Management', icon: Server },
    compliance: { name: 'Compliance Reports', icon: FileText },
    integrations: { name: 'Integrations', icon: Users },
    settings: { name: 'Settings & RBAC', icon: Settings }
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Sidebar */}
      <div className="fixed inset-y-0 left-0 w-64 bg-white shadow-lg z-10">
        <div className="flex items-center justify-center h-16 border-b">
          <Shield className="w-8 h-8 text-blue-600" />
          <span className="ml-2 text-xl font-bold text-gray-800">SIEMSoar</span>
        </div>
        <nav className="mt-5 px-2">
          {Object.entries(modules).map(([key, module]) => {
            const Icon = module.icon
            return (
              <button
                key={key}
                onClick={() => setSelectedTab(key)}
                className={`w-full flex items-center px-4 py-2 mt-1 text-sm rounded-lg transition-colors ${
                  selectedTab === key
                    ? 'bg-blue-50 text-blue-700'
                    : 'text-gray-700 hover:bg-gray-100'
                }`}
              >
                <Icon className="w-5 h-5 mr-3" />
                {module.name}
              </button>
            )
          })}
        </nav>
      </div>

      {/* Main Content */}
      <div className="ml-64">
        {/* Header */}
        <header className="bg-white shadow-sm border-b sticky top-0 z-10">
          <div className="px-6 py-4 flex justify-between items-center">
            <div>
              <h1 className="text-2xl font-bold text-gray-800">{modules[selectedTab]?.name}</h1>
              <p className="text-sm text-gray-600 mt-1">Real-time security monitoring and incident response</p>
            </div>
            <div className="flex items-center space-x-4">
              <div className="flex items-center space-x-2">
                <div className="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
                <span className="text-sm text-gray-600">Connected to Wazuh</span>
              </div>
              <div className="w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center">
                <span className="text-white text-sm font-semibold">SA</span>
              </div>
            </div>
          </div>
        </header>

        {/* Stats Cards */}
        <div className="p-6">
          <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-6">
            <div className="bg-white rounded-lg shadow p-6">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-gray-500 text-sm">Active Alerts</p>
                  <p className="text-2xl font-bold text-red-600">47</p>
                </div>
                <Bell className="w-8 h-8 text-red-400" />
              </div>
            </div>
            <div className="bg-white rounded-lg shadow p-6">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-gray-500 text-sm">Active Agents</p>
                  <p className="text-2xl font-bold text-green-600">156</p>
                </div>
                <Server className="w-8 h-8 text-green-400" />
              </div>
            </div>
            <div className="bg-white rounded-lg shadow p-6">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-gray-500 text-sm">Open Cases</p>
                  <p className="text-2xl font-bold text-orange-600">23</p>
                </div>
                <Activity className="w-8 h-8 text-orange-400" />
              </div>
            </div>
            <div className="bg-white rounded-lg shadow p-6">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-gray-500 text-sm">Security Score</p>
                  <p className="text-2xl font-bold text-blue-600">78%</p>
                </div>
                <Shield className="w-8 h-8 text-blue-400" />
              </div>
            </div>
          </div>

          {/* Real-time Alerts Section */}
          <div className="bg-white rounded-lg shadow">
            <div className="p-6 border-b">
              <h2 className="text-lg font-semibold flex items-center gap-2">
                <Zap className="w-5 h-5 text-yellow-500" />
                Real-time Alerts
                <span className="ml-2 text-xs bg-green-100 text-green-800 px-2 py-1 rounded animate-pulse">LIVE</span>
              </h2>
            </div>
            <div className="divide-y">
              {realtimeAlerts.map((alert) => (
                <div key={alert.id} className="p-4 hover:bg-gray-50">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      {alert.severity === 'critical' ? (
                        <XCircle className="w-5 h-5 text-red-600" />
                      ) : alert.severity === 'high' ? (
                        <AlertTriangle className="w-5 h-5 text-orange-600" />
                      ) : (
                        <AlertTriangle className="w-5 h-5 text-yellow-600" />
                      )}
                      <div>
                        <div className="font-medium text-gray-900">{alert.message}</div>
                        <div className="text-sm text-gray-500">Source: {alert.source}</div>
                      </div>
                    </div>
                    <div className="text-sm text-gray-400">{alert.time}</div>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Modules Grid Preview */}
          <div className="mt-6">
            <h2 className="text-lg font-semibold mb-4">Available Security Modules</h2>
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
              {Object.entries(modules).slice(1, 7).map(([key, module]) => {
                const Icon = module.icon
                return (
                  <div key={key} className="bg-white rounded-lg shadow p-4 hover:shadow-md transition-shadow cursor-pointer">
                    <div className="flex items-center gap-3">
                      <div className="p-2 bg-blue-100 rounded-lg">
                        <Icon className="w-5 h-5 text-blue-600" />
                      </div>
                      <div>
                        <h3 className="font-medium text-gray-900">{module.name}</h3>
                        <p className="text-xs text-gray-500">Click to access module</p>
                      </div>
                    </div>
                  </div>
                )
              })}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}

export default App
