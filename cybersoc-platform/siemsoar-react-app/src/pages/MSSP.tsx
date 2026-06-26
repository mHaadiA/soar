import React, { useState } from 'react';
import { motion } from 'framer-motion';
import { 
  Building2, Users, Activity, Shield, 
  DollarSign, TrendingUp, CheckCircle,
  Globe, Phone, Mail, Settings,
  BarChart3, AlertTriangle, Server
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import { StatusBadge } from '../components/ui/StatusBadge';
import toast from 'react-hot-toast';

interface Customer {
  id: string;
  name: string;
  industry: string;
  status: 'active' | 'onboarding' | 'suspended';
  agents: number;
  alerts: number;
  sla: number;
  tier: 'premium' | 'standard' | 'basic';
}

const mockCustomers: Customer[] = [
  { id: 'CUST-001', name: 'TechCorp Inc.', industry: 'Technology', status: 'active', agents: 45, alerts: 234, sla: 99.5, tier: 'premium' },
  { id: 'CUST-002', name: 'Finance Bank', industry: 'Finance', status: 'active', agents: 78, alerts: 567, sla: 98.9, tier: 'premium' },
  { id: 'CUST-003', name: 'HealthCare Systems', industry: 'Healthcare', status: 'onboarding', agents: 23, alerts: 89, sla: 97.5, tier: 'standard' }
];

export default function MSSP() {
  const [customers, setCustomers] = useState<Customer[]>(mockCustomers);

  const stats = {
    totalCustomers: customers.length,
    activeCustomers: customers.filter(c => c.status === 'active').length,
    totalAlerts: customers.reduce((sum, c) => sum + c.alerts, 0),
    avgSLA: (customers.reduce((sum, c) => sum + c.sla, 0) / customers.length).toFixed(1)
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 p-6 lg:p-8">
      <motion.div initial={{ opacity: 0, y: -20 }} animate={{ opacity: 1, y: 0 }} className="mb-8">
        <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 bg-clip-text text-transparent">
          MSSP Command Center
        </h1>
        <p className="text-gray-500 mt-2">Managed Security Service Provider - Multi-tenant Security Management</p>
      </motion.div>

      {/* Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <GlassCard className="p-6"><div className="flex justify-between"><div><p className="text-gray-500 text-sm">Total Customers</p><p className="text-2xl font-bold">{stats.totalCustomers}</p></div><Building2 className="w-8 h-8 text-blue-500" /></div></GlassCard>
        <GlassCard className="p-6"><div className="flex justify-between"><div><p className="text-gray-500 text-sm">Active Tenants</p><p className="text-2xl font-bold text-green-600">{stats.activeCustomers}</p></div><Users className="w-8 h-8 text-green-500" /></div></GlassCard>
        <GlassCard className="p-6"><div className="flex justify-between"><div><p className="text-gray-500 text-sm">Total Alerts (24h)</p><p className="text-2xl font-bold text-orange-600">{stats.totalAlerts}</p></div><AlertTriangle className="w-8 h-8 text-orange-500" /></div></GlassCard>
        <GlassCard className="p-6"><div className="flex justify-between"><div><p className="text-gray-500 text-sm">Avg SLA</p><p className="text-2xl font-bold text-green-600">{stats.avgSLA}%</p></div><CheckCircle className="w-8 h-8 text-green-500" /></div></GlassCard>
      </div>

      {/* Customers Table */}
      <GlassCard className="p-6">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <Building2 className="w-5 h-5" />
          Managed Customers
        </h2>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50"><tr><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Customer</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Industry</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Status</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Agents</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Alerts</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">SLA</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Tier</th><th className="px-4 py-3 text-left text-xs font-medium text-gray-500">Actions</th></tr></thead>
            <tbody className="divide-y">
              {customers.map(customer => (
                <tr key={customer.id} className="hover:bg-gray-50">
                  <td className="px-4 py-3"><div className="font-medium">{customer.name}</div><div className="text-xs text-gray-500">{customer.id}</div></td>
                  <td className="px-4 py-3">{customer.industry}</td>
                  <td className="px-4 py-3"><StatusBadge status={customer.status === 'active' ? 'online' : customer.status === 'onboarding' ? 'active' : 'offline'} /></td>
                  <td className="px-4 py-3">{customer.agents}</td>
                  <td className="px-4 py-3">{customer.alerts}</td>
                  <td className="px-4 py-3"><span className="text-green-600 font-semibold">{customer.sla}%</span></td>
                  <td className="px-4 py-3"><span className={`px-2 py-1 rounded text-xs ${customer.tier === 'premium' ? 'bg-yellow-100 text-yellow-800' : 'bg-gray-100 text-gray-800'}`}>{customer.tier}</span></td>
                  <td className="px-4 py-3"><button className="text-blue-600 hover:text-blue-800">View Details</button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </GlassCard>
    </div>
  );
}
