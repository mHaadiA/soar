import React, { useState } from 'react'
import { Settings, Key, Users, Bell, Database, Globe } from 'lucide-react'

export default function SettingsPage() {
  const [activeTab, setActiveTab] = useState('users')
  return (
    <div className="p-6"><h1 className="text-2xl font-bold text-gray-800 mb-6">Settings & RBAC</h1>
    <div className="bg-white rounded-lg shadow"><div className="border-b"><div className="flex space-x-4 px-6"><button onClick={() => setActiveTab('users')} className={`py-4 px-2 ${activeTab === 'users' ? 'border-b-2 border-blue-600 text-blue-600' : 'text-gray-500'}`}>Users & Roles</button><button onClick={() => setActiveTab('rbac')} className={`py-4 px-2 ${activeTab === 'rbac' ? 'border-b-2 border-blue-600 text-blue-600' : 'text-gray-500'}`}>RBAC Policies</button></div></div>
    <div className="p-6">{activeTab === 'users' && <div><h3 className="text-lg font-semibold mb-4">User Management</h3><table className="w-full"><thead className="bg-gray-50"><tr><th className="px-4 py-2 text-left">User</th><th className="px-4 py-2 text-left">Role</th><th className="px-4 py-2 text-left">Status</th></tr></thead><tbody><tr className="border-t"><td className="px-4 py-2">admin@siemsoar.com</td><td className="px-4 py-2">Super Admin</td><td className="px-4 py-2 text-green-600">Active</td></tr></tbody></table></div>}
    {activeTab === 'rbac' && <div><h3 className="text-lg font-semibold mb-4">Role-Based Access Control</h3><div className="space-y-4"><div className="p-4 bg-gray-50 rounded"><div className="font-semibold">Super Admin</div><div className="text-sm text-gray-600">Full system access</div></div><div className="p-4 bg-gray-50 rounded"><div className="font-semibold">SOC Analyst</div><div className="text-sm text-gray-600">Alert investigation, case management</div></div></div></div>}</div></div></div>
  )
}
