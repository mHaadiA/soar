import React, { useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { 
  LayoutDashboard, 
  Bell, 
  AlertTriangle, 
  Shield, 
  Server, 
  Settings,
  Menu,
  X,
  LogOut,
  User,
  FileText,
  Activity,
  Zap,
  Globe,
  Network,
  Package,
  Bug,
  TrendingUp,
  FileCheck,
  Users,
  Key,
  Map,
  Target,
  HardDrive,
  BarChart3,
  Radio,
  Eye,
  BookOpen
} from 'lucide-react'

interface LayoutProps {
  children: React.ReactNode
}

const navigation = [
  { name: 'SOC Command Center', href: '/soc-center', icon: Radio, category: 'SOC Operations' },
  { name: 'Dashboard', href: '/', icon: LayoutDashboard, category: 'SOC Operations' },
  { name: 'Global Attack Map', href: '/attack-map', icon: Globe, category: 'Threat Intelligence' },
  { name: 'Threat Intelligence', href: '/threat-intel', icon: Target, category: 'Threat Intelligence' },
  { name: 'Infrastructure Topology', href: '/topology', icon: Network, category: 'Infrastructure' },
  { name: 'Asset Inventory', href: '/assets', icon: Package, category: 'Infrastructure' },
  { name: 'Vulnerability Management', href: '/vulnerabilities', icon: Bug, category: 'Security' },
  { name: 'Security Posture', href: '/posture', icon: Shield, category: 'Security' },
  { name: 'Alerts & Rules', href: '/alerts', icon: AlertTriangle, category: 'Detection' },
  { name: 'Case Management', href: '/cases', icon: FileCheck, category: 'Response' },
  { name: 'Compliance Reports', href: '/compliance', icon: FileText, category: 'Compliance' },
  { name: 'Forensic Analysis', href: '/forensic', icon: Search, category: 'Investigation' },
  { name: 'Agent Management', href: '/agents', icon: Server, category: 'Infrastructure' },
  { name: 'Real-time Monitor', href: '/realtime', icon: Zap, category: 'Monitoring' },
  { name: 'Integrations', href: '/integrations', icon: Users, category: 'Administration' },
  { name: 'RBAC & Settings', href: '/settings', icon: Key, category: 'Administration' },
]

export default function Layout({ children }: LayoutProps) {
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const location = useLocation()

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Mobile sidebar */}
      <div className={`fixed inset-0 z-40 lg:hidden ${sidebarOpen ? 'block' : 'hidden'}`}>
        <div className="fixed inset-0 bg-gray-600 bg-opacity-75" onClick={() => setSidebarOpen(false)} />
        <div className="relative flex flex-col flex-1 w-64 bg-white">
          <div className="absolute top-0 right-0 p-2">
            <button onClick={() => setSidebarOpen(false)} className="p-2 text-gray-500">
              <X className="w-6 h-6" />
            </button>
          </div>
          <SidebarContent />
        </div>
      </div>

      {/* Desktop sidebar */}
      <div className="hidden lg:fixed lg:inset-y-0 lg:flex lg:w-80 lg:flex-col">
        <SidebarContent />
      </div>

      {/* Main content */}
      <div className="lg:pl-80">
        <div className="sticky top-0 z-10 bg-white shadow-sm">
          <div className="flex items-center justify-between px-4 py-4 lg:px-8">
            <button onClick={() => setSidebarOpen(true)} className="lg:hidden">
              <Menu className="w-6 h-6" />
            </button>
            <div className="flex items-center space-x-4">
              <button className="p-2 text-gray-400 hover:text-gray-500 relative">
                <Bell className="w-5 h-5" />
                <span className="absolute top-1 right-1 w-2 h-2 bg-red-600 rounded-full"></span>
              </button>
              <div className="flex items-center space-x-3">
                <div className="w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center">
                  <User className="w-5 h-5 text-white" />
                </div>
                <span className="text-sm font-medium">SOC Admin</span>
                <LogOut className="w-5 h-5 text-gray-400 cursor-pointer hover:text-gray-600" />
              </div>
            </div>
          </div>
        </div>
        <main>{children}</main>
      </div>
    </div>
  )

  function SidebarContent() {
    // Group navigation by category
    const categories = navigation.reduce((acc, item) => {
      if (!acc[item.category]) acc[item.category] = []
      acc[item.category].push(item)
      return acc
    }, {} as Record<string, typeof navigation>)

    return (
      <div className="flex flex-col flex-1 pt-5 pb-4 overflow-y-auto">
        <div className="flex items-center justify-center flex-shrink-0 px-4 mb-8">
          <div className="text-center">
            <h1 className="text-2xl font-bold bg-gradient-to-r from-blue-600 to-purple-600 bg-clip-text text-transparent">
              SIEMSoar
            </h1>
            <p className="text-xs text-gray-500 mt-1">Enterprise SOC Platform</p>
          </div>
        </div>
        
        <nav className="flex-1 px-2 space-y-6">
          {Object.entries(categories).map(([category, items]) => (
            <div key={category}>
              <h3 className="px-2 text-xs font-semibold text-gray-400 uppercase tracking-wider">
                {category}
              </h3>
              <div className="mt-2 space-y-1">
                {items.map((item) => {
                  const isActive = location.pathname === item.href
                  return (
                    <Link
                      key={item.name}
                      to={item.href}
                      className={`group flex items-center px-2 py-2 text-sm font-medium rounded-md transition-colors ${
                        isActive
                          ? 'bg-gray-100 text-gray-900'
                          : 'text-gray-600 hover:bg-gray-50 hover:text-gray-900'
                      }`}
                    >
                      <item.icon className={`mr-3 h-5 w-5 ${
                        isActive ? 'text-blue-600' : 'text-gray-400 group-hover:text-gray-500'
                      }`} />
                      {item.name}
                    </Link>
                  )
                })}
              </div>
            </div>
          ))}
        </nav>
      </div>
    )
  }
}
