import React, { useEffect, useState } from 'react';
import { Activity, Shield, AlertTriangle, Server, TrendingUp, Clock } from 'lucide-react';
import { LineChart, Line, AreaChart, Area, BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, PieChart, Pie, Cell } from 'recharts';
import { getAlerts, getAlertStats, getAgents } from '../services/wazuh-api';
import toast from 'react-hot-toast';

export default function Dashboard() {
  const [stats, setStats] = useState({
    totalAlerts: 0,
    criticalAlerts: 0,
    highAlerts: 0,
    mediumAlerts: 0,
    lowAlerts: 0,
    activeAgents: 0,
  });
  const [alertTrends, setAlertTrends] = useState([]);
  const [severityData, setSeverityData] = useState([]);
  const [topRules, setTopRules] = useState([]);
  const [loading, setLoading] = useState(true);
  const [recentAlerts, setRecentAlerts] = useState([]);

  useEffect(() => {
    fetchDashboardData();
    
    // Refresh every 30 seconds
    const interval = setInterval(fetchDashboardData, 30000);
    return () => clearInterval(interval);
  }, []);

  const fetchDashboardData = async () => {
    try {
      setLoading(true);
      
      // Fetch alerts
      const alertsResponse = await getAlerts({ limit: 50 });
      const alerts = alertsResponse.hits?.hits || [];
      setRecentAlerts(alerts);
      
      // Calculate stats
      const critical = alerts.filter((a: any) => a._source?.['rule.level'] >= 12).length;
      const high = alerts.filter((a: any) => a._source?.['rule.level'] >= 8 && a._source?.['rule.level'] < 12).length;
      const medium = alerts.filter((a: any) => a._source?.['rule.level'] >= 4 && a._source?.['rule.level'] < 8).length;
      const low = alerts.filter((a: any) => a._source?.['rule.level'] < 4).length;
      
      // Fetch agents
      const agentsResponse = await getAgents();
      const activeAgents = agentsResponse.data?.affected_items?.filter((a: any) => a.status === 'active').length || 0;
      
      setStats({
        totalAlerts: alerts.length,
        criticalAlerts: critical,
        highAlerts: high,
        mediumAlerts: medium,
        lowAlerts: low,
        activeAgents: activeAgents,
      });
      
      // Prepare severity data for pie chart
      setSeverityData([
        { name: 'Critical', value: critical, color: '#EF4444' },
        { name: 'High', value: high, color: '#F97316' },
        { name: 'Medium', value: medium, color: '#EAB308' },
        { name: 'Low', value: low, color: '#3B82F6' },
      ]);
      
      // Get top rules
      const ruleCounts = new Map();
      alerts.forEach((alert: any) => {
        const ruleName = alert._source?.['rule.description'] || 'Unknown';
        ruleCounts.set(ruleName, (ruleCounts.get(ruleName) || 0) + 1);
      });
      
      const topRulesList = Array.from(ruleCounts.entries())
        .map(([rule, count]) => ({ rule, count }))
        .sort((a, b) => b.count - a.count)
        .slice(0, 5);
      setTopRules(topRulesList);
      
      // Generate alert trends (last 24 hours)
      const hourCounts = new Array(24).fill(0);
      alerts.forEach((alert: any) => {
        const timestamp = alert._source?.timestamp;
        if (timestamp) {
          const hour = new Date(timestamp).getHours();
          hourCounts[hour]++;
        }
      });
      
      const trends = hourCounts.map((count, hour) => ({
        hour: `${hour.toString().padStart(2, '0')}:00`,
        alerts: count,
      }));
      setAlertTrends(trends);
      
    } catch (error) {
      console.error('Error fetching dashboard data:', error);
      toast.error('Failed to fetch dashboard data. Using demo mode.');
    } finally {
      setLoading(false);
    }
  };

  const statCards = [
    { title: 'Total Alerts', value: stats.totalAlerts, icon: AlertTriangle, color: 'bg-blue-500' },
    { title: 'Critical Alerts', value: stats.criticalAlerts, icon: Shield, color: 'bg-red-500' },
    { title: 'High Alerts', value: stats.highAlerts, icon: Shield, color: 'bg-orange-500' },
    { title: 'Active Agents', value: stats.activeAgents, icon: Server, color: 'bg-green-500' },
  ];

  if (loading && stats.totalAlerts === 0) {
    return (
      <div className="flex items-center justify-center h-screen">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
          <p className="mt-4 text-gray-600">Loading dashboard data...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="p-6">
      <div className="mb-8">
        <h1 className="text-2xl font-semibold text-gray-900">Security Dashboard</h1>
        <p className="text-gray-600 mt-1">Real-time security monitoring and incident response</p>
      </div>

      {/* Stats Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        {statCards.map((stat, index) => (
          <div key={index} className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-gray-500 text-sm">{stat.title}</p>
                <p className="text-2xl font-bold mt-2">{stat.value}</p>
              </div>
              <div className={`${stat.color} p-3 rounded-full`}>
                <stat.icon className="w-6 h-6 text-white" />
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Charts */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4">Alert Trends (Last 24 Hours)</h2>
          <ResponsiveContainer width="100%" height={300}>
            <AreaChart data={alertTrends}>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis dataKey="hour" />
              <YAxis />
              <Tooltip />
              <Area type="monotone" dataKey="alerts" stroke="#3B82F6" fill="#93C5FD" />
            </AreaChart>
          </ResponsiveContainer>
        </div>

        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4">Alert Severity Distribution</h2>
          <ResponsiveContainer width="100%" height={300}>
            <PieChart>
              <Pie
                data={severityData}
                cx="50%"
                cy="50%"
                labelLine={false}
                label={({ name, percent }) => `${name} ${(percent * 100).toFixed(0)}%`}
                outerRadius={100}
                fill="#8884d8"
                dataKey="value"
              >
                {severityData.map((entry: any, index: number) => (
                  <Cell key={`cell-${index}`} fill={entry.color} />
                ))}
              </Pie>
              <Tooltip />
            </PieChart>
          </ResponsiveContainer>
        </div>
      </div>

      {/* Recent Alerts */}
      <div className="bg-white rounded-lg shadow">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold">Recent Alerts</h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Timestamp</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Rule</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Level</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Source IP</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Agent</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              {recentAlerts.slice(0, 10).map((alert: any, index: number) => {
                const source = alert._source;
                const level = source?.['rule.level'] || 0;
                return (
                  <tr key={index} className="hover:bg-gray-50">
                    <td className="px-6 py-4 text-sm">
                      {source?.timestamp ? new Date(source.timestamp).toLocaleString() : 'N/A'}
                    </td>
                    <td className="px-6 py-4 text-sm">{source?.['rule.description'] || 'Unknown'}</td>
                    <td className="px-6 py-4">
                      <span className={`px-2 py-1 rounded text-xs font-semibold ${
                        level >= 12 ? 'bg-red-100 text-red-800' :
                        level >= 8 ? 'bg-orange-100 text-orange-800' :
                        level >= 4 ? 'bg-yellow-100 text-yellow-800' :
                        'bg-blue-100 text-blue-800'
                      }`}>
                        {level}
                      </span>
                    </td>
                    <td className="px-6 py-4 text-sm">{source?.data?.srcip || 'N/A'}</td>
                    <td className="px-6 py-4 text-sm">{source?.agent?.name || 'N/A'}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
