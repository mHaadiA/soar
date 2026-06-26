import React, { useState } from 'react'
import { Globe, Target, Activity, MapPin, TrendingUp, AlertCircle } from 'lucide-react'

export default function GlobalAttackMap() {
  const [attacks] = useState([
    { country: 'Russia', attacks: 1243, severity: 'critical', lat: 55.7558, lng: 37.6173 },
    { country: 'China', attacks: 987, severity: 'high', lat: 39.9042, lng: 116.4074 },
    { country: 'USA', attacks: 2345, severity: 'medium', lat: 40.7128, lng: -74.0060 },
    { country: 'Germany', attacks: 1234, severity: 'medium', lat: 52.5200, lng: 13.4050 },
    { country: 'UK', attacks: 987, severity: 'high', lat: 51.5074, lng: -0.1278 },
  ])

  const [liveAttacks] = useState([
    { source: '185.130.5.253', target: 'Web Server', type: 'SSH Brute Force', time: 'Just now' },
    { source: '45.33.22.11', target: 'Database', type: 'SQL Injection', time: '2 min ago' },
    { source: '103.45.67.89', target: 'Firewall', type: 'Port Scan', time: '5 min ago' },
  ])

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">Global Attack Map</h1>
        <p className="text-gray-600">Real-time visualization of global cyber attacks</p>
      </div>

      {/* Map Visualization */}
      <div className="bg-gradient-to-br from-gray-900 to-gray-800 rounded-lg shadow-lg p-6 mb-8 min-h-[400px] relative">
        <div className="absolute inset-0 opacity-10">
          <div className="absolute top-1/2 left-1/2 w-96 h-96 bg-blue-500 rounded-full blur-3xl"></div>
        </div>
        
        <h2 className="text-white text-lg font-semibold mb-4 relative z-10">Live Attack Map</h2>
        
        <div className="relative z-10 grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-black bg-opacity-50 rounded-lg p-4">
            <h3 className="text-green-400 font-semibold mb-3 flex items-center gap-2">
              <Target className="w-4 h-4" />
              Top Attack Origins
            </h3>
            <div className="space-y-3">
              {attacks.map((attack) => (
                <div key={attack.country}>
                  <div className="flex justify-between text-sm mb-1">
                    <span className="text-gray-300">{attack.country}</span>
                    <span className="text-red-400">{attack.attacks} attacks</span>
                  </div>
                  <div className="w-full bg-gray-700 rounded-full h-2">
                    <div className="bg-red-500 rounded-full h-2" style={{ width: `${(attack.attacks / 2500) * 100}%` }}></div>
                  </div>
                </div>
              ))}
            </div>
          </div>

          <div className="bg-black bg-opacity-50 rounded-lg p-4">
            <h3 className="text-red-400 font-semibold mb-3 flex items-center gap-2">
              <Activity className="w-4 h-4" />
              Live Attack Feed
            </h3>
            <div className="space-y-2">
              {liveAttacks.map((attack, idx) => (
                <div key={idx} className="border-b border-gray-700 pb-2">
                  <div className="flex justify-between text-sm">
                    <span className="text-yellow-400">{attack.type}</span>
                    <span className="text-gray-400 text-xs">{attack.time}</span>
                  </div>
                  <div className="text-xs text-gray-400 mt-1">
                    {attack.source} → {attack.target}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="absolute bottom-4 left-4 right-4 z-10">
          <div className="bg-black bg-opacity-50 rounded-lg p-3">
            <div className="flex justify-between text-xs text-gray-400">
              <span>🌍 Active Regions: 12</span>
              <span>⚡ Live Attacks: 1,247/min</span>
              <span>🎯 Most Targeted: Financial</span>
            </div>
          </div>
        </div>
      </div>

      {/* Attack Statistics */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="text-center">
            <TrendingUp className="w-8 h-8 text-red-600 mx-auto mb-2" />
            <div className="text-2xl font-bold">+23%</div>
            <div className="text-sm text-gray-600">Attack Volume (24h)</div>
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="text-center">
            <MapPin className="w-8 h-8 text-blue-600 mx-auto mb-2" />
            <div className="text-2xl font-bold">47</div>
            <div className="text-sm text-gray-600">Countries Affected</div>
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <div className="text-center">
            <AlertCircle className="w-8 h-8 text-yellow-600 mx-auto mb-2" />
            <div className="text-2xl font-bold">8.2k</div>
            <div className="text-sm text-gray-600">Blocked Attempts</div>
          </div>
        </div>
      </div>
    </div>
  )
}
