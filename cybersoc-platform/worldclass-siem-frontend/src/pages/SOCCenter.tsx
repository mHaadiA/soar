import React, { useState, useEffect } from 'react';
import { 
  Activity, 
  Users, 
  Clock, 
  AlertTriangle, 
  CheckCircle, 
  TrendingUp,
  Target,
  Zap,
  BarChart3,
  Shield,
  Network,
  Radio,
  Eye,
  Bell
} from 'lucide-react';

interface SOCMetric {
  name: string;
  value: number;
  trend: number;
  status: 'good' | 'warning' | 'critical';
}

interface ActiveIncident {
  id: string;
  title: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  assignedTo: string;
  startedAt: string;
  status: 'investigating' | 'contained' | 'eradicating' | 'recovering';
}

interface Analyst {
  name: string;
  role: string;
  status: 'online' | 'busy' | 'offline';
  currentTask: string;
  load: number;
}

export default function SOCCenter() {
  const [metrics, setMetrics] = useState<SOCMetric[]>([
    { name: 'Active Alerts', value: 47, trend: 12, status: 'warning' },
    { name: 'MTTD', value: 4.2, trend: -8, status: 'good' },
    { name: 'MTTR', value: 32.5, trend: -15, status: 'good' },
    { name: 'Analysts Online', value: 8, trend: 0, status: 'good' }
  ]);

  const [incidents, setIncidents] = useState<ActiveIncident[]>([
    { id: 'INC-001', title: 'SSH Brute Force Attack', severity: 'critical', assignedTo: 'John Doe', startedAt: '10 min ago', status: 'investigating' },
    { id: 'INC-002', title: 'Malware Detection', severity: 'high', assignedTo: 'Jane Smith', startedAt: '25 min ago', status: 'contained' },
    { id: 'INC-003', title: 'Unusual Data Exfiltration', severity: 'critical', assignedTo: 'Mike Johnson', startedAt: '45 min ago', status: 'investigating' },
  ]);

  const [analysts, setAnalysts] = useState<Analyst[]>([
    { name: 'John Doe', role: 'Lead Analyst', status: 'busy', currentTask: 'INC-001', load: 85 },
    { name: 'Jane Smith', role: 'Threat Hunter', status: 'online', currentTask: 'Monitoring', load: 45 },
    { name: 'Mike Johnson', role: 'Incident Responder', status: 'busy', currentTask: 'INC-003', load: 90 },
    { name: 'Sarah Wilson', role: 'Forensic Analyst', status: 'online', currentTask: 'Analysis', load: 60 },
  ]);

  const getSeverityColor = (severity: string) => {
    switch(severity) {
      case 'critical': return 'bg-red-600';
      case 'high': return 'bg-orange-500';
      case 'medium': return 'bg-yellow-500';
      default: return 'bg-blue-500';
    }
  };

  const getStatusColor = (status: string) => {
    switch(status) {
      case 'online': return 'bg-green-500';
      case 'busy': return 'bg-orange-500';
      default: return 'bg-gray-500';
    }
  };

  return (
    <div className="p-6">
      {/* Header */}
      <div className="mb-8">
        <h1 className="text-2xl font-semibold text-gray-900">SOC Command & Control Center</h1>
        <p className="text-gray-600 mt-1">Centralized security operations monitoring and incident response</p>
      </div>

      {/* SOC Metrics */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        {metrics.map((metric, idx) => (
          <div key={idx} className="bg-white rounded-lg shadow p-6">
            <div className="flex justify-between items-start">
              <div>
                <p className="text-gray-500 text-sm">{metric.name}</p>
                <p className="text-2xl font-bold mt-2">{metric.value}</p>
                <p className={`text-sm mt-2 ${metric.trend < 0 ? 'text-green-600' : 'text-red-600'}`}>
                  {metric.trend > 0 ? '↑' : '↓'} {Math.abs(metric.trend)}% from yesterday
                </p>
              </div>
              <div className={`p-3 rounded-full ${
                metric.status === 'good' ? 'bg-green-100' : 
                metric.status === 'warning' ? 'bg-yellow-100' : 'bg-red-100'
              }`}>
                {metric.name === 'Active Alerts' ? <AlertTriangle className="w-6 h-6 text-yellow-600" /> :
                 metric.name === 'MTTD' ? <Clock className="w-6 h-6 text-blue-600" /> :
                 <Users className="w-6 h-6 text-green-600" />}
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Active Incidents & Analyst Status */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        {/* Active Incidents */}
        <div className="bg-white rounded-lg shadow">
          <div className="p-6 border-b">
            <h2 className="text-lg font-semibold flex items-center gap-2">
              <Target className="w-5 h-5 text-red-600" />
              Active Incidents
            </h2>
          </div>
          <div className="divide-y">
            {incidents.map((incident) => (
              <div key={incident.id} className="p-4 hover:bg-gray-50">
                <div className="flex justify-between items-start mb-2">
                  <div>
                    <span className={`inline-block w-2 h-2 rounded-full ${getSeverityColor(incident.severity)} mr-2`}></span>
                    <span className="font-semibold">{incident.id}</span>
                    <span className="text-gray-600 ml-2">{incident.title}</span>
                  </div>
                  <span className={`px-2 py-1 rounded text-xs ${
                    incident.status === 'investigating' ? 'bg-red-100 text-red-800' :
                    incident.status === 'contained' ? 'bg-yellow-100 text-yellow-800' :
                    'bg-green-100 text-green-800'
                  }`}>
                    {incident.status}
                  </span>
                </div>
                <div className="text-sm text-gray-500">
                  Assigned to: {incident.assignedTo} • Started: {incident.startedAt}
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Analyst Status */}
        <div className="bg-white rounded-lg shadow">
          <div className="p-6 border-b">
            <h2 className="text-lg font-semibold flex items-center gap-2">
              <Users className="w-5 h-5 text-blue-600" />
              Analyst Status
            </h2>
          </div>
          <div className="divide-y">
            {analysts.map((analyst, idx) => (
              <div key={idx} className="p-4">
                <div className="flex justify-between items-center mb-2">
                  <div className="flex items-center gap-2">
                    <div className={`w-2 h-2 rounded-full ${getStatusColor(analyst.status)}`}></div>
                    <span className="font-medium">{analyst.name}</span>
                    <span className="text-sm text-gray-500">{analyst.role}</span>
                  </div>
                  <span className="text-sm">{analyst.load}% load</span>
                </div>
                <div className="w-full bg-gray-200 rounded-full h-2">
                  <div className="bg-blue-600 rounded-full h-2" style={{ width: `${analyst.load}%` }}></div>
                </div>
                <div className="text-sm text-gray-500 mt-2">Current: {analyst.currentTask}</div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* SOC Performance */}
      <div className="bg-white rounded-lg shadow p-6">
        <h2 className="text-lg font-semibold flex items-center gap-2 mb-4">
          <TrendingUp className="w-5 h-5 text-green-600" />
          SOC Performance Metrics
        </h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div className="text-center p-4 bg-gray-50 rounded-lg">
            <div className="text-2xl font-bold text-blue-600">98.5%</div>
            <div className="text-sm text-gray-600">SLA Compliance</div>
          </div>
          <div className="text-center p-4 bg-gray-50 rounded-lg">
            <div className="text-2xl font-bold text-green-600">142</div>
            <div className="text-sm text-gray-600">Incidents Resolved (30d)</div>
          </div>
          <div className="text-center p-4 bg-gray-50 rounded-lg">
            <div className="text-2xl font-bold text-orange-600">4.2min</div>
            <div className="text-sm text-gray-600">Average Response Time</div>
          </div>
        </div>
      </div>
    </div>
  );
}
