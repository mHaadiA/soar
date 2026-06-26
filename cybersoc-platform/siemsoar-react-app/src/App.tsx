import React, { useState } from 'react'
import Dashboard from './pages/Dashboard'
import SOCCenter from './pages/SOCCenter'
import GlobalAttackMap from './pages/GlobalAttackMap'
import ThreatIntel from './pages/ThreatIntel'
import InfrastructureTopology from './pages/InfrastructureTopology'
import AssetInventory from './pages/AssetInventory'
import VulnerabilityManagement from './pages/VulnerabilityManagement'
import AgentManagement from './pages/AgentManagement'
import ComplianceReports from './pages/ComplianceReports'
import Integrations from './pages/Integrations'
import Settings from './pages/Settings'
import { Shield, Activity, Globe, Target, Network, Package, Bug, Server, FileText, Plug, Settings as SettingsIcon, LayoutDashboard } from 'lucide-react'

function App() {
  const [currentPage, setCurrentPage] = useState('dashboard')

  const menuItems = [
    { id: 'dashboard', name: 'Dashboard', icon: LayoutDashboard, component: Dashboard },
    { id: 'soc', name: 'SOC Command Center', icon: Activity, component: SOCCenter },
    { id: 'attackmap', name: 'Global Attack Map', icon: Globe, component: GlobalAttackMap },
    { id: 'threatintel', name: 'Threat Intelligence', icon: Target, component: ThreatIntel },
    { id: 'topology', name: 'Infrastructure Topology', icon: Network, component: InfrastructureTopology },
    { id: 'assets', name: 'Asset Inventory', icon: Package, component: AssetInventory },
    { id: 'vulnerabilities', name: 'Vulnerability Management', icon: Bug, component: VulnerabilityManagement },
    { id: 'agents', name: 'Agent Management', icon: Server, component: AgentManagement },
    { id: 'compliance', name: 'Compliance Reports', icon: FileText, component: ComplianceReports },
    { id: 'integrations', name: 'Integrations', icon: Plug, component: Integrations },
    { id: 'settings', name: 'Settings & RBAC', icon: SettingsIcon, component: Settings },
  ]

  const CurrentComponent = menuItems.find(item => item.id === currentPage)?.component || Dashboard

  return (
    <div className="min-h-screen bg-gray-50 flex">
      {/* Sidebar */}
      <div className="w-64 bg-white shadow-lg fixed h-full overflow-y-auto">
        <div className="flex items-center justify-center h-16 border-b">
          <Shield className="w-8 h-8 text-blue-600" />
          <span className="ml-2 text-xl font-bold text-gray-800">SIEMSoar</span>
        </div>
        <nav className="mt-5 px-2">
          {menuItems.map((item) => {
            const Icon = item.icon
            return (
              <button
                key={item.id}
                onClick={() => setCurrentPage(item.id)}
                className={`w-full flex items-center px-4 py-2 mt-1 text-sm rounded-lg transition-colors ${
                  currentPage === item.id
                    ? 'bg-blue-50 text-blue-700'
                    : 'text-gray-700 hover:bg-gray-100'
                }`}
              >
                <Icon className="w-5 h-5 mr-3" />
                {item.name}
              </button>
            )
          })}
        </nav>
      </div>

      {/* Main Content */}
      <div className="ml-64 flex-1">
        <CurrentComponent />
      </div>
    </div>
  )
}

export default App
