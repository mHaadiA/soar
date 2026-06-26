import React, { useState, useEffect } from 'react';
import { 
  MapPin, 
  Target, 
  Activity, 
  Clock, 
  TrendingUp,
  Globe,
  AlertCircle
} from 'lucide-react';

interface AttackOrigin {
  id: string;
  country: string;
  city: string;
  lat: number;
  lng: number;
  attacks: number;
  severity: 'critical' | 'high' | 'medium' | 'low';
  lastSeen: string;
}

interface AttackTarget {
  id: string;
  country: string;
  city: string;
  lat: number;
  lng: number;
  attacks: number;
  type: string;
}

export default function GlobalAttackMap() {
  const [attackOrigins, setAttackOrigins] = useState<AttackOrigin[]>([
    { id: '1', country: 'Russia', city: 'Moscow', lat: 55.7558, lng: 37.6173, attacks: 1243, severity: 'critical', lastSeen: 'Now' },
    { id: '2', country: 'China', city: 'Beijing', lat: 39.9042, lng: 116.4074, attacks: 987, severity: 'high', lastSeen: '2 min ago' },
    { id: '3', country: 'North Korea', city: 'Pyongyang', lat: 39.0392, lng: 125.7625, attacks: 456, severity: 'high', lastSeen: '5 min ago' },
    { id: '4', country: 'Iran', city: 'Tehran', lat: 35.6892, lng: 51.3890, attacks: 234, severity: 'medium', lastSeen: '10 min ago' },
    { id: '5', country: 'USA', city: 'New York', lat: 40.7128, lng: -74.0060, attacks: 567, severity: 'medium', lastSeen: '3 min ago' },
  ]);

  const [attackTargets, setAttackTargets] = useState<AttackTarget[]>([
    { id: '1', country: 'USA', city: 'San Francisco', lat: 37.7749, lng: -122.4194, attacks: 2345, type: 'Financial' },
    { id: '2', country: 'Germany', city: 'Frankfurt', lat: 50.1109, lng: 8.6821, attacks: 1234, type: 'Banking' },
    { id: '3', country: 'UK', city: 'London', lat: 51.5074, lng: -0.1278, attacks: 987, type: 'Government' },
    { id: '4', country: 'Singapore', city: 'Singapore', lat: 1.3521, lng: 103.8198, attacks: 765, type: 'Tech' },
  ]);

  const [selectedRegion, setSelectedRegion] = useState<string | null>(null);

  const getSeverityColor = (severity: string) => {
    switch(severity) {
      case 'critical': return 'bg-red-600';
      case 'high': return 'bg-orange-500';
      case 'medium': return 'bg-yellow-500';
      default: return 'bg-blue-500';
    }
  };

  // Top attacking countries
  const topAttackers = [...attackOrigins].sort((a, b) => b.attacks - a.attacks).slice(0, 5);

  return (
    <div className="p-6">
      <div className="mb-8">
        <h1 className="text-2xl font-semibold text-gray-900">Global Attack Map & Threat Heat Map</h1>
        <p className="text-gray-600 mt-1">Real-time visualization of global cyber attacks and threat intelligence</p>
      </div>

      {/* Map Visualization (Simplified - In production use Leaflet/Mapbox) */}
      <div className="bg-gradient-to-br from-gray-900 to-gray-800 rounded-lg shadow-lg p-6 mb-8 min-h-[400px] relative overflow-hidden">
        <div className="absolute inset-0 opacity-10">
          <div className="absolute top-1/2 left-1/2 w-96 h-96 bg-blue-500 rounded-full blur-3xl"></div>
        </div>
        
        <h2 className="text-white text-lg font-semibold mb-4 relative z-10">Live Attack Map</h2>
        
        <div className="relative z-10 grid grid-cols-1 md:grid-cols-2 gap-4">
          {/* Attack Origins */}
          <div className="bg-black bg-opacity-50 rounded-lg p-4">
            <h3 className="text-green-400 font-semibold mb-3 flex items-center gap-2">
              <Target className="w-4 h-4" />
              Attack Origins (Top 5)
            </h3>
            <div className="space-y-2">
              {topAttackers.map((origin) => (
                <div key={origin.id} className="flex justify-between items-center text-sm">
                  <div className="flex items-center gap-2">
                    <div className={`w-2 h-2 rounded-full ${getSeverityColor(origin.severity)}`}></div>
                    <span className="text-gray-300">{origin.city}, {origin.country}</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-red-400">{origin.attacks}</span>
                    <span className="text-gray-500 text-xs">attacks</span>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Attack Targets */}
          <div className="bg-black bg-opacity-50 rounded-lg p-4">
            <h3 className="text-red-400 font-semibold mb-3 flex items-center gap-2">
              <Globe className="w-4 h-4" />
              Primary Targets
            </h3>
            <div className="space-y-2">
              {attackTargets.map((target) => (
                <div key={target.id} className="flex justify-between items-center text-sm">
                  <div>
                    <span className="text-gray-300">{target.city}, {target.country}</span>
                    <span className="text-gray-500 text-xs ml-2">({target.type})</span>
                  </div>
                  <span className="text-orange-400">{target.attacks} attacks</span>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* Attack Animation Lines (Simplified) */}
        <div className="absolute bottom-4 left-4 right-4 z-10">
          <div className="bg-black bg-opacity-50 rounded-lg p-3">
            <div className="flex items-center justify-between text-xs text-gray-400">
              <span>🌍 Active Regions: {attackOrigins.length}</span>
              <span>⚡ Live Attacks: {attackOrigins.reduce((sum, a) => sum + a.attacks, 0)}</span>
              <span>🎯 Targets: {attackTargets.length}</span>
            </div>
          </div>
        </div>
      </div>

      {/* Threat Heat Map Stats */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        {/* Geographic Distribution */}
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <MapPin className="w-5 h-5 text-red-600" />
            Geographic Threat Distribution
          </h2>
          <div className="space-y-3">
            {attackOrigins.map((origin) => (
              <div key={origin.id}>
                <div className="flex justify-between text-sm mb-1">
                  <span>{origin.country}</span>
                  <span className="font-semibold">{origin.attacks} attacks</span>
                </div>
                <div className="w-full bg-gray-200 rounded-full h-2">
                  <div 
                    className={`${getSeverityColor(origin.severity)} rounded-full h-2 transition-all`}
                    style={{ width: `${(origin.attacks / 1500) * 100}%` }}
                  ></div>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Attack Timeline */}
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <Activity className="w-5 h-5 text-blue-600" />
            Attack Intensity (Last 24 Hours)
          </h2>
          <div className="h-48 flex items-end gap-2">
            {[65, 78, 92, 88, 95, 87, 76, 84, 91, 88, 79, 82].map((value, idx) => (
              <div key={idx} className="flex-1 flex flex-col items-center gap-2">
                <div 
                  className="w-full bg-gradient-to-t from-red-500 to-red-600 rounded-t"
                  style={{ height: `${value}%` }}
                ></div>
                <span className="text-xs text-gray-500">{idx}h</span>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Live Attack Feed */}
      <div className="bg-white rounded-lg shadow p-6">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <AlertCircle className="w-5 h-5 text-yellow-600 animate-pulse" />
          Live Attack Feed
        </h2>
        <div className="space-y-2">
          {[
            { time: 'Just now', attack: 'SSH Brute Force', source: '185.130.5.253', target: 'Web Server', location: 'Russia → USA' },
            { time: '2 min ago', attack: 'SQL Injection', source: '45.33.22.11', target: 'Database', location: 'China → Germany' },
            { time: '5 min ago', attack: 'DDoS Attack', source: 'Multiple', target: 'Firewall', location: 'Global → Singapore' },
            { time: '8 min ago', attack: 'Malware Download', source: '103.45.67.89', target: 'Workstation', location: 'Iran → UK' },
          ].map((attack, idx) => (
            <div key={idx} className="flex items-center justify-between p-3 bg-gray-50 rounded-lg">
              <div className="flex items-center gap-3">
                <div className="w-2 h-2 bg-red-500 rounded-full animate-pulse"></div>
                <div>
                  <div className="font-medium text-sm">{attack.attack}</div>
                  <div className="text-xs text-gray-500">{attack.location}</div>
                </div>
              </div>
              <div className="text-right">
                <div className="text-xs text-gray-500">{attack.time}</div>
                <div className="text-xs font-mono">{attack.source} → {attack.target}</div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
