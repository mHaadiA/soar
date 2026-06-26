import React, { useState } from 'react'
import { Users, Activity, Clock, CheckCircle, AlertCircle, UserCheck, Target, Radio, Eye } from 'lucide-react'

export default function SOCCenter() {
  const [analysts] = useState([
    { name: 'John Doe', role: 'Lead Analyst', status: 'online', load: 85, incidents: 3 },
    { name: 'Jane Smith', role: 'Threat Hunter', status: 'online', load: 45, incidents: 1 },
    { name: 'Mike Johnson', role: 'Incident Responder', status: 'busy', load: 95, incidents: 5 },
    { name: 'Sarah Wilson', role: 'Forensic Analyst', status: 'online', load: 60, incidents: 2 },
  ])

  const [activeIncidents] = useState([
    { id: 'INC-001', title: 'SSH Brute Force Attack', severity: 'critical', assignedTo: 'John Doe', started: '10 min ago', status: 'investigating' },
    { id: 'INC-002', title: 'Malware Detection', severity: 'high', assignedTo: 'Mike Johnson', started: '25 min ago', status: 'contained' },
    { id: 'INC-003', title: 'Data Exfiltration', severity: 'critical', assignedTo: 'Jane Smith', started: '45 min ago', status: 'analyzing' },
  ])

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">SOC Command Center</h1>
        <p className="text-gray-600">Centralized security operations monitoring and coordination</p>
      </div>

      {/* SOC Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Analysts Online</p>
              <p className="text-2xl font-bold text-green-600">8/12</p>
            </div>
            <Users className="w-8 h-8 text-green-400" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Active Incidents</p>
              <p className="text-2xl font-bold text-orange-600">12</p>
            </div>
            <Target className="w-8 h-8 text-orange-400" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">MTTD</p>
              <p className="text-2xl font-bold text-blue-600">4.2min</p>
            </div>
            <Clock className="w-8 h-8 text-blue-400" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">SLA Compliance</p>
              <p className="text-2xl font-bold text-purple-600">98.5%</p>
            </div>
            <CheckCircle className="w-8 h-8 text-purple-400" />
          </div>
        </div>
      </div>

      {/* Analyst Status */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow">
          <div className="p-6 border-b">
            <h2 className="text-lg font-semibold flex items-center gap-2">
              <UserCheck className="w-5 h-5" />
              Analyst Status
            </h2>
          </div>
          <div className="divide-y">
            {analysts.map((analyst, idx) => (
              <div key={idx} className="p-4">
                <div className="flex justify-between items-center mb-2">
                  <div className="flex items-center gap-2">
                    <div className={`w-2 h-2 rounded-full ${analyst.status === 'online' ? 'bg-green-500' : analyst.status === 'busy' ? 'bg-red-500' : 'bg-yellow-500'}`}></div>
                    <span className="font-medium">{analyst.name}</span>
                    <span className="text-sm text-gray-500">{analyst.role}</span>
                  </div>
                  <span className="text-sm">{analyst.load}% load</span>
                </div>
                <div className="w-full bg-gray-200 rounded-full h-2">
                  <div className="bg-blue-600 rounded-full h-2" style={{ width: `${analyst.load}%` }}></div>
                </div>
                <div className="text-sm text-gray-500 mt-2">Active Incidents: {analyst.incidents}</div>
              </div>
            ))}
          </div>
        </div>

        {/* Active Incidents */}
        <div className="bg-white rounded-lg shadow">
          <div className="p-6 border-b">
            <h2 className="text-lg font-semibold flex items-center gap-2">
              <Radio className="w-5 h-5 text-red-500 animate-pulse" />
              Active Incidents
            </h2>
          </div>
          <div className="divide-y">
            {activeIncidents.map((incident) => (
              <div key={incident.id} className="p-4 hover:bg-gray-50">
                <div className="flex justify-between items-start mb-2">
                  <div>
                    <span className="font-semibold">{incident.id}</span>
                    <span className="ml-2 text-gray-700">{incident.title}</span>
                  </div>
                  <span className={`px-2 py-1 rounded text-xs font-semibold ${
                    incident.severity === 'critical' ? 'bg-red-100 text-red-800' : 'bg-orange-100 text-orange-800'
                  }`}>{incident.severity}</span>
                </div>
                <div className="text-sm text-gray-500">
                  Assigned: {incident.assignedTo} • Started: {incident.started} • Status: {incident.status}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Quick Actions */}
      <div className="bg-gradient-to-r from-blue-600 to-purple-600 rounded-lg shadow p-6 text-white">
        <div className="flex items-center justify-between">
          <div>
            <h3 className="text-lg font-semibold">Incident Response Quick Actions</h3>
            <p className="text-blue-100 mt-1">Launch playbooks, escalate incidents, or request assistance</p>
          </div>
          <div className="flex gap-3">
            <button className="px-4 py-2 bg-white text-blue-600 rounded-lg hover:bg-gray-100">Launch Playbook</button>
            <button className="px-4 py-2 bg-blue-700 text-white rounded-lg hover:bg-blue-800">Escalate</button>
          </div>
        </div>
      </div>
    </div>
  )
}
