import React, { useEffect, useState } from 'react';
import { wazuhApi } from '../services/wazuhApi';
import { Shield, AlertTriangle, Server, CheckCircle } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, Cell } from 'recharts';

const StatCard = ({ title, value, icon: Icon, color }) => (
  <div className="bg-slate-800 p-6 rounded-xl border border-slate-700">
    <div className="flex items-center justify-between">
      <div>
        <p className="text-slate-400 text-sm">{title}</p>
        <p className="text-3xl font-bold mt-1">{value}</p>
      </div>
      <div className={`p-3 rounded-lg ${color}`}>
        <Icon size={24} className="text-white" />
      </div>
    </div>
  </div>
);

const Dashboard = () => {
  const [stats, setStats] = useState({ agents: 0, alerts: 0, incidents: 0 });
  const [chartData, setChartData] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const loadData = async () => {
      try {
        // In a real app, these would be real API calls
        const agentsRes = await wazuhApi.getAgents();
        const alertsRes = await wazuhApi.getAlerts();
        
        const agentCount = agentsRes.data?.affected || 0;
        const alertCount = alertsRes.data?.affected || 0;
        
        setStats({
          agents: agentCount,
          alerts: alertCount,
          incidents: Math.floor(alertCount * 0.15), // Mock calculation
        });

        // Mock chart data based on real count
        const mockChart = Array.from({ length: 7 }, (_, i) => ({
          name: `Day ${i+1}`,
          alerts: Math.floor(Math.random() * alertCount / 2),
          incidents: Math.floor(Math.random() * alertCount / 5),
        }));
        setChartData(mockChart);
      } catch (err) {
        console.error(err);
      } finally {
        setLoading(false);
      }
    };
    loadData();
  }, []);

  if (loading) return <div className="text-slate-400">Loading Wazuh Data...</div>;

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <StatCard title="Total Agents" value={stats.agents} icon={Server} color="bg-blue-500" />
        <StatCard title="Active Alerts" value={stats.alerts} icon={AlertTriangle} color="bg-yellow-500" />
        <StatCard title="Critical Incidents" value={stats.incidents} icon={Shield} color="bg-red-500" />
        <StatCard title="System Status" value="Healthy" icon={CheckCircle} color="bg-green-500" />
      </div>

      <div className="bg-slate-800 p-6 rounded-xl border border-slate-700 h-96">
        <h3 className="text-lg font-semibold mb-4">Alert Trends (Last 7 Days)</h3>
        <ResponsiveContainer width="100%" height="100%">
          <BarChart data={chartData}>
            <XAxis dataKey="name" stroke="#94a3b8" />
            <YAxis stroke="#94a3b8" />
            <Tooltip contentStyle={{ backgroundColor: '#1e293b', borderColor: '#334155' }} />
            <Bar dataKey="alerts" fill="#3b82f6" radius={[4, 4, 0, 0]} />
            <Bar dataKey="incidents" fill="#ef4444" radius={[4, 4, 0, 0]} />
          </BarChart>
        </ResponsiveContainer>
      </div>
    </div>
  );
};

export default Dashboard;
