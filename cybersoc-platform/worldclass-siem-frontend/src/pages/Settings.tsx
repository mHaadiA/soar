import React, { useState } from 'react';
import { Key, Users, Shield, Bell, Database, Globe } from 'lucide-react';

export default function Settings() {
  const [activeTab, setActiveTab] = useState('users');

  const tabs = [
    { id: 'users', name: 'Users & Roles', icon: Users },
    { id: 'rbac', name: 'RBAC Policies', icon: Key },
    { id: 'notifications', name: 'Notifications', icon: Bell },
    { id: 'system', name: 'System Settings', icon: Database },
  ];

  return (
    <div className="p-6">
      <h1 className="text-2xl font-semibold text-gray-900">Settings & RBAC</h1>
      <p className="text-gray-600 mt-1">Configure system settings and access controls</p>
      
      <div className="mt-8 bg-white rounded-lg shadow">
        <div className="border-b">
          <div className="flex space-x-4 px-6">
            {tabs.map(tab => (
              <button
                key={tab.id}
                onClick={() => setActiveTab(tab.id)}
                className={`py-4 px-2 flex items-center gap-2 border-b-2 transition-colors ${
                  activeTab === tab.id
                    ? 'border-blue-600 text-blue-600'
                    : 'border-transparent text-gray-500 hover:text-gray-700'
                }`}
              >
                <tab.icon className="w-4 h-4" />
                {tab.name}
              </button>
            ))}
          </div>
        </div>
        
        <div className="p-6">
          {activeTab === 'users' && (
            <div>
              <h3 className="text-lg font-semibold mb-4">User Management</h3>
              <table className="w-full">
                <thead className="bg-gray-50">
                  <tr>
                    <th className="px-4 py-2 text-left">User</th>
                    <th className="px-4 py-2 text-left">Role</th>
                    <th className="px-4 py-2 text-left">Status</th>
                    <th className="px-4 py-2 text-left">Last Active</th>
                  </tr>
                </thead>
                <tbody>
                  <tr className="border-t">
                    <td className="px-4 py-2">admin@siemsoar.com</td>
                    <td className="px-4 py-2">Super Admin</td>
                    <td className="px-4 py-2 text-green-600">Active</td>
                    <td className="px-4 py-2">2024-02-15</td>
                  </tr>
                  <tr className="border-t">
                    <td className="px-4 py-2">analyst@siemsoar.com</td>
                    <td className="px-4 py-2">SOC Analyst</td>
                    <td className="px-4 py-2 text-green-600">Active</td>
                    <td className="px-4 py-2">2024-02-15</td>
                  </tr>
                </tbody>
              </table>
            </div>
          )}
          
          {activeTab === 'rbac' && (
            <div>
              <h3 className="text-lg font-semibold mb-4">Role-Based Access Control</h3>
              <div className="space-y-4">
                <div className="p-4 bg-gray-50 rounded">
                  <div className="font-semibold">Super Admin</div>
                  <div className="text-sm text-gray-600">Full system access, user management, configuration</div>
                </div>
                <div className="p-4 bg-gray-50 rounded">
                  <div className="font-semibold">SOC Analyst</div>
                  <div className="text-sm text-gray-600">Alert investigation, case management, reporting</div>
                </div>
                <div className="p-4 bg-gray-50 rounded">
                  <div className="font-semibold">Viewer</div>
                  <div className="text-sm text-gray-600">Read-only access to dashboards and reports</div>
                </div>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
