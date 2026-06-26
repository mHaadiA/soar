import React, { useState } from 'react'
import { Shield, AlertTriangle, CheckCircle, Search, Filter, Target, Bug, Database, Globe } from 'lucide-react'

export default function ThreatIntel() {
  const [threats] = useState([
    { id: 1, indicator: '185.130.5.253', type: 'IP', severity: 'critical', confidence: 95, source: 'AlienVault', tags: ['malware', 'c2'] },
    { id: 2, indicator: 'evil-domain.com', type: 'Domain', severity: 'high', confidence: 88, source: 'VirusTotal', tags: ['phishing'] },
    { id: 3, indicator: 'd41d8cd98f00b204e9800998ecf8427e', type: 'Hash', severity: 'high', confidence: 92, source: 'MISP', tags: ['ransomware'] },
  ])

  const [cves] = useState([
    { id: 'CVE-2024-1234', name: 'Apache Log4j RCE', cvss: 10.0, severity: 'critical', exploited: true, published: '2024-01-15' },
    { id: 'CVE-2024-5678', name: 'Spring Framework Injection', cvss: 9.8, severity: 'critical', exploited: false, published: '2024-02-01' },
  ])

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">Threat Intelligence</h1>
        <p className="text-gray-600">Real-time threat indicators and vulnerability intelligence</p>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-gradient-to-r from-red-500 to-red-600 rounded-lg p-6 text-white">
          <div className="text-2xl font-bold">12</div>
          <div className="text-sm opacity-90">Critical Threats</div>
        </div>
        <div className="bg-gradient-to-r from-orange-500 to-orange-600 rounded-lg p-6 text-white">
          <div className="text-2xl font-bold">47</div>
          <div className="text-sm opacity-90">Active IOCs</div>
        </div>
        <div className="bg-gradient-to-r from-yellow-500 to-yellow-600 rounded-lg p-6 text-white">
          <div className="text-2xl font-bold">8</div>
          <div className="text-sm opacity-90">New CVEs Today</div>
        </div>
        <div className="bg-gradient-to-r from-blue-500 to-blue-600 rounded-lg p-6 text-white">
          <div className="text-2xl font-bold">95%</div>
          <div className="text-sm opacity-90">Threat Coverage</div>
        </div>
      </div>

      {/* Threat Indicators Table */}
      <div className="bg-white rounded-lg shadow mb-8">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold flex items-center gap-2">
            <Target className="w-5 h-5" />
            Active Threat Indicators
          </h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Indicator</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Type</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Severity</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Confidence</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Source</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Tags</th>
              </tr></thead>
            <tbody className="divide-y">
              {threats.map((threat) => (
                <tr key={threat.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4 font-mono text-sm">{threat.indicator}</td>
                  <td className="px-6 py-4"><span className="px-2 py-1 bg-gray-100 rounded text-xs">{threat.type}</span></td>
                  <td className="px-6 py-4"><span className={`px-2 py-1 rounded text-xs font-semibold ${threat.severity === 'critical' ? 'bg-red-100 text-red-800' : 'bg-orange-100 text-orange-800'}`}>{threat.severity}</span></td>
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      <div className="w-16 bg-gray-200 rounded-full h-2"><div className="bg-blue-600 rounded-full h-2" style={{ width: `${threat.confidence}%` }}></div></div>
                      <span className="text-sm">{threat.confidence}%</span>
                    </div>
                  </td>
                  <td className="px-6 py-4">{threat.source}</td>
                  <td className="px-6 py-4"><div className="flex gap-1">{threat.tags.map(tag => <span key={tag} className="px-2 py-0.5 bg-gray-100 rounded text-xs">#{tag}</span>)}</div></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* CVEs Section */}
      <div className="bg-white rounded-lg shadow">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold flex items-center gap-2">
            <Bug className="w-5 h-5" />
            Critical Vulnerabilities (CVEs)
          </h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr><th className="px-6 py-3 text-left text-xs font-medium text-gray-500">CVE ID</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Description</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">CVSS</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Exploited</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500">Published</th>
              </tr></thead>
            <tbody className="divide-y">
              {cves.map((cve) => (
                <tr key={cve.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4 font-mono text-sm font-semibold text-red-600">{cve.id}</td>
                  <td className="px-6 py-4">{cve.name}</td>
                  <td className="px-6 py-4 font-bold">{cve.cvss}</td>
                  <td className="px-6 py-4">{cve.exploited ? <span className="text-red-600">Yes</span> : <span className="text-green-600">No</span>}</td>
                  <td className="px-6 py-4">{cve.published}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
