import React, { useState, useEffect } from 'react';
import { Activity, Wifi, WifiOff, AlertCircle, Clock, Zap, Eye, Bell } from 'lucide-react';
import { useWebSocket } from '../hooks/useWebSocket';
import toast from 'react-hot-toast';

interface LiveAlert {
  id: string;
  timestamp: string;
  rule: {
    description: string;
    level: number;
  };
  agent: {
    name: string;
  };
  data: {
    srcip: string;
  };
}

export default function Realtime() {
  const [liveAlerts, setLiveAlerts] = useState<LiveAlert[]>([]);
  const [alertCount, setAlertCount] = useState(0);
  const wsUrl = import.meta.env.VITE_WS_URL || 'ws://10.50.35.186:3101/ws';
  const { lastMessage, isConnected } = useWebSocket(wsUrl);

  // Simulate real-time alerts for demo
  useEffect(() => {
    // Generate demo alerts every 10 seconds if WebSocket is not connected
    if (!isConnected) {
      const interval = setInterval(() => {
        const demoAlert: LiveAlert = {
          id: Date.now().toString(),
          timestamp: new Date().toISOString(),
          rule: {
            description: `Demo Alert: ${Math.random() > 0.7 ? 'Critical ' : ''}Security Event`,
            level: Math.floor(Math.random() * 15) + 1,
          },
          agent: {
            name: `agent-${Math.floor(Math.random() * 5) + 1}`,
          },
          data: {
            srcip: `192.168.${Math.floor(Math.random() * 255)}.${Math.floor(Math.random() * 255)}`,
          },
        };
        setLiveAlerts(prev => [demoAlert, ...prev].slice(0, 50));
        setAlertCount(prev => prev + 1);
        
        if (demoAlert.rule.level >= 12) {
          toast.error(`🚨 ${demoAlert.rule.description}`, { duration: 5000 });
        }
      }, 10000);
      
      return () => clearInterval(interval);
    }
  }, [isConnected]);

  // Handle real WebSocket messages
  useEffect(() => {
    if (lastMessage) {
      const newAlert: LiveAlert = {
        id: Date.now().toString(),
        timestamp: new Date().toISOString(),
        rule: {
          description: lastMessage.rule?.description || 'Security Alert',
          level: lastMessage.rule?.level || 5,
        },
        agent: {
          name: lastMessage.agent?.name || 'Unknown',
        },
        data: {
          srcip: lastMessage.data?.srcip || 'Unknown',
        },
      };
      setLiveAlerts(prev => [newAlert, ...prev].slice(0, 50));
      setAlertCount(prev => prev + 1);
    }
  }, [lastMessage]);

  const getSeverityBadge = (level: number) => {
    if (level >= 12) {
      return { color: 'bg-red-600', text: 'CRITICAL', textColor: 'text-red-600' };
    } else if (level >= 8) {
      return { color: 'bg-orange-500', text: 'HIGH', textColor: 'text-orange-500' };
    } else if (level >= 4) {
      return { color: 'bg-yellow-500', text: 'MEDIUM', textColor: 'text-yellow-600' };
    } else {
      return { color: 'bg-blue-500', text: 'LOW', textColor: 'text-blue-600' };
    }
  };

  return (
    <div className="p-6">
      {/* Header */}
      <div className="mb-8">
        <div className="flex justify-between items-center">
          <div>
            <h1 className="text-2xl font-semibold text-gray-900">Real-time Monitor</h1>
            <p className="text-gray-600 mt-1">Live security event stream and alerts</p>
          </div>
          <div className="flex items-center gap-4">
            <div className={`flex items-center gap-2 px-4 py-2 rounded-lg ${isConnected ? 'bg-green-100' : 'bg-gray-100'}`}>
              {isConnected ? <Wifi className="w-4 h-4 text-green-600" /> : <WifiOff className="w-4 h-4 text-gray-600" />}
              <span className={`text-sm font-medium ${isConnected ? 'text-green-600' : 'text-gray-600'}`}>
                {isConnected ? 'Connected' : 'Demo Mode'}
              </span>
            </div>
            <div className="flex items-center gap-2 px-4 py-2 bg-blue-100 rounded-lg">
              <Bell className="w-4 h-4 text-blue-600" />
              <span className="text-sm font-medium text-blue-600">{alertCount} alerts today</span>
            </div>
          </div>
        </div>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Total Alerts (24h)</p>
              <p className="text-2xl font-bold mt-2">{liveAlerts.length}</p>
            </div>
            <Zap className="w-8 h-8 text-yellow-500" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Critical Alerts</p>
              <p className="text-2xl font-bold mt-2 text-red-600">
                {liveAlerts.filter(a => a.rule.level >= 12).length}
              </p>
            </div>
            <AlertCircle className="w-8 h-8 text-red-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Avg Response Time</p>
              <p className="text-2xl font-bold mt-2">2.4s</p>
            </div>
            <Clock className="w-8 h-8 text-green-600" />
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-gray-500 text-sm">Active Incidents</p>
              <p className="text-2xl font-bold mt-2">3</p>
            </div>
            <Activity className="w-8 h-8 text-purple-600" />
          </div>
        </div>
      </div>

      {/* Live Alerts Stream */}
      <div className="bg-white rounded-lg shadow">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold flex items-center gap-2">
            <Eye className="w-5 h-5" />
            Live Alert Stream
            {!isConnected && (
              <span className="ml-2 text-xs text-yellow-600 bg-yellow-100 px-2 py-1 rounded">
                Demo Mode - Simulated Alerts
              </span>
            )}
          </h2>
        </div>
        <div className="overflow-y-auto max-h-[600px]">
          {liveAlerts.length === 0 ? (
            <div className="text-center py-12">
              <Activity className="w-12 h-12 text-gray-400 mx-auto mb-4" />
              <p className="text-gray-500">Waiting for alerts...</p>
              <p className="text-sm text-gray-400 mt-2">Real-time alerts will appear here</p>
            </div>
          ) : (
            <div className="divide-y divide-gray-200">
              {liveAlerts.map((alert, index) => {
                const severity = getSeverityBadge(alert.rule.level);
                return (
                  <div key={alert.id} className="p-4 hover:bg-gray-50 transition-colors">
                    <div className="flex items-start justify-between">
                      <div className="flex-1">
                        <div className="flex items-center gap-3 mb-2">
                          <span className={`px-2 py-1 rounded text-xs font-bold text-white ${severity.color}`}>
                            {severity.text}
                          </span>
                          <span className="text-xs text-gray-500">
                            {new Date(alert.timestamp).toLocaleTimeString()}
                          </span>
                          <span className="text-xs text-gray-500">Agent: {alert.agent.name}</span>
                        </div>
                        <p className="text-sm font-medium text-gray-900 mb-1">{alert.rule.description}</p>
                        <div className="flex gap-4 text-xs text-gray-500">
                          <span>Source IP: {alert.data.srcip}</span>
                          <span>Level: {alert.rule.level}</span>
                        </div>
                      </div>
                      <button className="px-3 py-1 text-sm bg-blue-50 text-blue-600 rounded hover:bg-blue-100 transition-colors">
                        Investigate
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </div>

      {/* Auto-scroll to bottom indicator */}
      {liveAlerts.length > 0 && (
        <div className="fixed bottom-4 right-4">
          <button 
            onClick={() => window.scrollTo({ top: document.body.scrollHeight, behavior: 'smooth' })}
            className="bg-blue-600 text-white p-2 rounded-full shadow-lg hover:bg-blue-700 transition-colors"
          >
            <Zap className="w-5 h-5" />
          </button>
        </div>
      )}
    </div>
  );
}
