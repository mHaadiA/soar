import React, { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { 
  Activity, Shield, AlertTriangle, Server, Bell, Zap, 
  TrendingUp, Users, Clock, Target, Database, Wifi, 
  ArrowUp, ArrowDown, DollarSign, Globe, Cpu, HardDrive,
  ChevronRight, Eye, Download, RefreshCw, Filter
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import { AnimatedNumber } from '../components/ui/AnimatedNumber';
import { StatusBadge } from '../components/ui/StatusBadge';
import { getAlerts, getAgents, testConnection } from '../services/wazuh-api';
import { LineChart, Line, AreaChart, Area, BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, PieChart, Pie, Cell } from 'recharts';
import toast from 'react-hot-toast';

export default function Dashboard() {
  const [stats, setStats] = useState({
    totalAlerts: 1247,
    criticalAlerts: 47,
    highAlerts: 89,
    mediumAlerts: 234,
    lowAlerts: 567,
    activeAgents: 156,
    responseTime: 4.2,
    threatScore: 78,
  });
  const [recentAlerts, setRecentAlerts] = useState([]);
  const [connected, setConnected] = useState(false);
  const [loading, setLoading] = useState(true);
  const [timeRange, setTimeRange] = useState('24h');

  useEffect(() => {
    fetchData();
    const interval = setInterval(fetchData, 30000);
    return () => clearInterval(interval);
  }, []);

  const fetchData = async () => {
    try {
      const isConnected = await testConnection();
      setConnected(isConnected);
      
      const alertsData = await getAlerts();
      const alerts = alertsData.hits?.hits || [];
      setRecentAlerts(alerts.slice(0, 5));
      
      if (alerts.length > 0) {
        const critical = alerts.filter((a: any) => a._source?.['rule.level'] >= 12).length;
        const high = alerts.filter((a: any) => a._source?.['rule.level'] >= 8 && a._source?.['rule.level'] < 12).length;
        setStats(prev => ({ ...prev, totalAlerts: alerts.length, criticalAlerts: critical, highAlerts: high }));
      }
    } catch (error) {
      console.error('Error:', error);
    } finally {
      setLoading(false);
    }
  };

  const statCards = [
    { title: 'Critical Alerts', value: stats.criticalAlerts, change: '+12%', icon: AlertTriangle, color: 'from-red-500 to-red-600', textColor: 'text-red-600', trend: 'up' },
    { title: 'Total Alerts', value: stats.totalAlerts, change: '+8%', icon: Bell, color: 'from-orange-500 to-orange-600', textColor: 'text-orange-600', trend: 'up' },
    { title: 'Active Agents', value: stats.activeAgents, change: '+5%', icon: Server, color: 'from-blue-500 to-blue-600', textColor: 'text-blue-600', trend: 'up' },
    { title: 'Response Time', value: `${stats.responseTime}min`, change: '-0.8%', icon: Clock, color: 'from-green-500 to-green-600', textColor: 'text-green-600', trend: 'down' },
  ];

  const alertTrends = [
    { hour: '00:00', alerts: 12, critical: 3 },
    { hour: '04:00', alerts: 8, critical: 1 },
    { hour: '08:00', alerts: 45, critical: 8 },
    { hour: '12:00', alerts: 67, critical: 12 },
    { hour: '16:00', alerts: 89, critical: 15 },
    { hour: '20:00', alerts: 34, critical: 5 },
  ];

  const severityData = [
    { name: 'Critical', value: stats.criticalAlerts, color: '#EF4444' },
    { name: 'High', value: stats.highAlerts, color: '#F97316' },
    { name: 'Medium', value: stats.mediumAlerts, color: '#EAB308' },
    { name: 'Low', value: stats.lowAlerts, color: '#3B82F6' },
  ];

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 dark:from-dark-bg dark:via-dark-bg dark:to-dark-bg/95">
      <div className="p-6 lg:p-8">
        {/* Header */}
        <motion.div 
          initial={{ opacity: 0, y: -20 }}
          animate={{ opacity: 1, y: 0 }}
          className="flex flex-col lg:flex-row justify-between items-start lg:items-center mb-8 gap-4"
        >
          <div>
            <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 dark:from-white dark:to-gray-400 bg-clip-text text-transparent">
              Security Dashboard
            </h1>
            <p className="text-gray-500 dark:text-gray-400 mt-2 flex items-center gap-2">
              <span className="inline-block w-1.5 h-1.5 rounded-full bg-green-500 animate-pulse" />
              Real-time security monitoring & analytics
            </p>
          </div>
          
          <div className="flex items-center gap-3">
            <div className={`flex items-center gap-2 px-4 py-2 rounded-full ${connected ? 'bg-green-50 dark:bg-green-900/20' : 'bg-yellow-50 dark:bg-yellow-900/20'}`}>
              <Wifi className={`w-4 h-4 ${connected ? 'text-green-500' : 'text-yellow-500'}`} />
              <span className={`text-sm font-medium ${connected ? 'text-green-700 dark:text-green-400' : 'text-yellow-700 dark:text-yellow-400'}`}>
                {connected ? 'Wazuh Connected' : 'Demo Mode'}
              </span>
            </div>
            <button 
              onClick={fetchData}
              className="p-2 rounded-full hover:bg-gray-100 dark:hover:bg-dark-card transition-colors"
            >
              <RefreshCw className="w-5 h-5 text-gray-500" />
            </button>
          </div>
        </motion.div>

        {/* Stats Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          {statCards.map((stat, idx) => (
            <motion.div
              key={idx}
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: idx * 0.1 }}
            >
              <GlassCard className="p-6" gradient>
                <div className="flex justify-between items-start">
                  <div>
                    <p className="text-sm text-gray-500 dark:text-gray-400 mb-2">{stat.title}</p>
                    <p className={`text-3xl font-bold ${stat.textColor}`}>
                      <AnimatedNumber value={typeof stat.value === 'number' ? stat.value : parseInt(stat.value)} />
                    </p>
                    <div className="flex items-center gap-1 mt-2">
                      {stat.trend === 'up' ? 
                        <ArrowUp className="w-3 h-3 text-green-500" /> : 
                        <ArrowDown className="w-3 h-3 text-red-500" />
                      }
                      <span className={`text-xs ${stat.trend === 'up' ? 'text-green-600' : 'text-red-600'}`}>
                        {stat.change}
                      </span>
                      <span className="text-xs text-gray-500">vs last week</span>
                    </div>
                  </div>
                  <div className={`p-3 rounded-2xl bg-gradient-to-br ${stat.color} shadow-lg`}>
                    <stat.icon className="w-6 h-6 text-white" />
                  </div>
                </div>
              </GlassCard>
            </motion.div>
          ))}
        </div>

        {/* Charts Row */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <GlassCard className="p-6">
            <div className="flex justify-between items-center mb-6">
              <h2 className="text-lg font-semibold text-gray-900 dark:text-white">Alert Trends</h2>
              <select className="text-sm border rounded-lg px-3 py-1 dark:bg-dark-card dark:border-dark-border">
                <option>Last 24 Hours</option>
                <option>Last 7 Days</option>
                <option>Last 30 Days</option>
              </select>
            </div>
            <ResponsiveContainer width="100%" height={300}>
              <AreaChart data={alertTrends}>
                <defs>
                  <linearGradient id="colorAlerts" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="#3B82F6" stopOpacity={0.3}/>
                    <stop offset="95%" stopColor="#3B82F6" stopOpacity={0}/>
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" stroke="#E5E7EB" />
                <XAxis dataKey="hour" stroke="#9CA3AF" />
                <YAxis stroke="#9CA3AF" />
                <Tooltip 
                  contentStyle={{ backgroundColor: 'white', borderRadius: '8px', border: 'none', boxShadow: '0 4px 6px -1px rgb(0 0 0 / 0.1)' }}
                />
                <Area type="monotone" dataKey="alerts" stroke="#3B82F6" fill="url(#colorAlerts)" />
                <Area type="monotone" dataKey="critical" stroke="#EF4444" fill="#EF4444" fillOpacity={0.1} />
              </AreaChart>
            </ResponsiveContainer>
          </GlassCard>

          <GlassCard className="p-6">
            <h2 className="text-lg font-semibold text-gray-900 dark:text-white mb-6">Alert Severity Distribution</h2>
            <ResponsiveContainer width="100%" height={300}>
              <PieChart>
                <Pie
                  data={severityData}
                  cx="50%"
                  cy="50%"
                  innerRadius={60}
                  outerRadius={100}
                  paddingAngle={5}
                  dataKey="value"
                  label={({ name, percent }) => `${name} ${(percent * 100).toFixed(0)}%`}
                >
                  {severityData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={entry.color} />
                  ))}
                </Pie>
                <Tooltip />
              </PieChart>
            </ResponsiveContainer>
          </GlassCard>
        </div>

        {/* Recent Alerts Table */}
        <GlassCard className="overflow-hidden">
          <div className="p-6 border-b border-gray-200 dark:border-dark-border">
            <div className="flex justify-between items-center">
              <h2 className="text-lg font-semibold text-gray-900 dark:text-white flex items-center gap-2">
                <Zap className="w-5 h-5 text-yellow-500" />
                Recent Security Alerts
                <StatusBadge status={connected ? 'online' : 'offline'} pulse={connected} />
              </h2>
              <button className="text-sm text-primary-600 hover:text-primary-700 flex items-center gap-1">
                View All <ChevronRight className="w-4 h-4" />
              </button>
            </div>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead className="bg-gray-50 dark:bg-dark-card/50">
                <tr>
                  <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Severity</th>
                  <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Alert Description</th>
                  <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Source IP</th>
                  <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Agent</th>
                  <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Time</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-200 dark:divide-dark-border">
                <AnimatePresence>
                  {recentAlerts.map((alert: any, idx) => {
                    const source = alert._source;
                    const level = source?.['rule.level'] || 0;
                    return (
                      <motion.tr
                        key={idx}
                        initial={{ opacity: 0, x: -20 }}
                        animate={{ opacity: 1, x: 0 }}
                        transition={{ delay: idx * 0.05 }}
                        className="hover:bg-gray-50 dark:hover:bg-dark-card/50 transition-colors cursor-pointer"
                      >
                        <td className="px-6 py-4">
                          <StatusBadge 
                            status={level >= 12 ? 'critical' : level >= 8 ? 'high' : level >= 4 ? 'medium' : 'low'} 
                          />
                        </td>
                        <td className="px-6 py-4 text-sm text-gray-900 dark:text-white">{source?.['rule.description'] || 'Security Event'}</td>
                        <td className="px-6 py-4 font-mono text-sm text-gray-600 dark:text-gray-400">{source?.data?.srcip || 'N/A'}</td>
                        <td className="px-6 py-4 text-sm text-gray-600 dark:text-gray-400">{source?.agent?.name || 'Unknown'}</td>
                        <td className="px-6 py-4 text-sm text-gray-500">
                          {source?.timestamp ? new Date(source.timestamp).toLocaleString() : 'N/A'}
                        </td>
                      </motion.tr>
                    );
                  })}
                </AnimatePresence>
              </tbody>
            </table>
          </div>
        </GlassCard>
      </div>
    </div>
  );
}
