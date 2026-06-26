import React, { useState, useEffect } from 'react';
import { 
  Globe, 
  AlertCircle, 
  Shield, 
  Target, 
  TrendingUp, 
  Map, 
  Clock,
  ExternalLink,
  Search,
  Filter,
  Activity,
  Database,
  Zap
} from 'lucide-react';
import toast from 'react-hot-toast';

interface ThreatIntel {
  id: string;
  indicator: string;
  type: 'IP' | 'DOMAIN' | 'URL' | 'HASH' | 'CVE';
  severity: 'critical' | 'high' | 'medium' | 'low';
  confidence: number;
  source: string;
  firstSeen: string;
  lastSeen: string;
  tags: string[];
  description: string;
}

interface CVE {
  id: string;
  description: string;
  cvssScore: number;
  severity: 'critical' | 'high' | 'medium' | 'low';
  published: string;
  exploited: boolean;
}

const mockThreatIntel: ThreatIntel[] = [
  {
    id: '1',
    indicator: '185.130.5.253',
    type: 'IP',
    severity: 'critical',
    confidence: 95,
    source: 'AlienVault OTX',
    firstSeen: '2024-02-10',
    lastSeen: '2024-02-15',
    tags: ['malware', 'c2', 'apt'],
    description: 'Known C2 server for Emotet malware family'
  },
  {
    id: '2',
    indicator: 'evil-domain.com',
    type: 'DOMAIN',
    severity: 'high',
    confidence: 88,
    source: 'VirusTotal',
    firstSeen: '2024-02-12',
    lastSeen: '2024-02-14',
    tags: ['phishing', 'fraud'],
    description: 'Domain used in active phishing campaigns'
  },
  {
    id: '3',
    indicator: 'CVE-2024-1234',
    type: 'CVE',
    severity: 'critical',
    confidence: 100,
    source: 'NVD',
    firstSeen: '2024-02-01',
    lastSeen: '2024-02-15',
    tags: ['remote-code-execution', 'critical'],
    description: 'Critical RCE vulnerability in Apache Log4j'
  },
  {
    id: '4',
    indicator: 'd41d8cd98f00b204e9800998ecf8427e',
    type: 'HASH',
    severity: 'high',
    confidence: 92,
    source: 'MISP',
    firstSeen: '2024-02-14',
    lastSeen: '2024-02-15',
    tags: ['ransomware', 'lockbit'],
    description: 'Known ransomware executable hash'
  }
];

const mockCVEs: CVE[] = [
  {
    id: 'CVE-2024-1234',
    description: 'Apache Log4j2 JNDI Injection Vulnerability',
    cvssScore: 10.0,
    severity: 'critical',
    published: '2024-01-15',
    exploited: true
  },
  {
    id: 'CVE-2024-5678',
    description: 'Spring Framework Expression Language Injection',
    cvssScore: 9.8,
    severity: 'critical',
    published: '2024-02-01',
    exploited: false
  },
  {
    id: 'CVE-2024-9012',
    description: 'Nginx Request Smuggling Vulnerability',
    cvssScore: 7.5,
    severity: 'high',
    published: '2024-02-10',
    exploited: true
  }
];

export default function ThreatIntel() {
  const [threats, setThreats] = useState<ThreatIntel[]>(mockThreatIntel);
  const [cves, setCves] = useState<CVE[]>(mockCVEs);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterType, setFilterType] = useState('all');
  const [loading, setLoading] = useState(false);
  const [selectedThreat, setSelectedThreat] = useState<ThreatIntel | null>(null);

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical': return 'bg-red-100 text-red-800 border-red-200';
      case 'high': return 'bg-orange-100 text-orange-800 border-orange-200';
      case 'medium': return 'bg-yellow-100 text-yellow-800 border-yellow-200';
      default: return 'bg-blue-100 text-blue-800 border-blue-200';
    }
  };

  const getTypeIcon = (type: string) => {
    switch (type) {
      case 'IP': return <Globe className="w-4 h-4" />;
      case 'DOMAIN': return <Globe className="w-4 h-4" />;
      case 'CVE': return <Shield className="w-4 h-4" />;
      case 'HASH': return <Database className="w-4 h-4" />;
      default: return <AlertCircle className="w-4 h-4" />;
    }
  };

  const getCVSSColor = (score: number) => {
    if (score >= 9) return 'text-red-600';
    if (score >= 7) return 'text-orange-600';
    if (score >= 4) return 'text-yellow-600';
    return 'text-blue-600';
  };

  const filteredThreats = threats.filter(threat => {
    const matchesSearch = threat.indicator.toLowerCase().includes(searchTerm.toLowerCase()) ||
                         threat.description.toLowerCase().includes(searchTerm.toLowerCase());
    const matchesType = filterType === 'all' || threat.type === filterType;
    return matchesSearch && matchesType;
  });

  return (
    <div className="p-6">
      <div className="mb-8">
        <h1 className="text-2xl font-semibold text-gray-900">Threat Intelligence</h1>
        <p className="text-gray-600 mt-1">Real-time threat indicators and vulnerability intelligence</p>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-gradient-to-r from-red-500 to-red-600 rounded-lg shadow p-6 text-white">
          <div className="flex items-center justify-between">
            <div>
              <div className="text-2xl font-bold">{threats.filter(t => t.severity === 'critical').length}</div>
              <div className="text-sm opacity-90">Critical Threats</div>
            </div>
            <AlertCircle className="w-8 h-8 opacity-80" />
          </div>
        </div>
        <div className="bg-gradient-to-r from-orange-500 to-orange-600 rounded-lg shadow p-6 text-white">
          <div className="flex items-center justify-between">
            <div>
              <div className="text-2xl font-bold">{threats.length}</div>
              <div className="text-sm opacity-90">Active Indicators</div>
            </div>
            <Target className="w-8 h-8 opacity-80" />
          </div>
        </div>
        <div className="bg-gradient-to-r from-purple-500 to-purple-600 rounded-lg shadow p-6 text-white">
          <div className="flex items-center justify-between">
            <div>
              <div className="text-2xl font-bold">{cves.filter(c => c.exploited).length}</div>
              <div className="text-sm opacity-90">Exploited CVEs</div>
            </div>
            <Shield className="w-8 h-8 opacity-80" />
          </div>
        </div>
        <div className="bg-gradient-to-r from-blue-500 to-blue-600 rounded-lg shadow p-6 text-white">
          <div className="flex items-center justify-between">
            <div>
              <div className="text-2xl font-bold">24/7</div>
              <div className="text-sm opacity-90">Active Monitoring</div>
            </div>
            <Activity className="w-8 h-8 opacity-80" />
          </div>
        </div>
      </div>

      {/* Filters */}
      <div className="bg-white rounded-lg shadow p-4 mb-6">
        <div className="flex flex-wrap gap-4">
          <div className="flex-1 min-w-[200px]">
            <div className="relative">
              <Search className="absolute left-3 top-2.5 w-5 h-5 text-gray-400" />
              <input
                type="text"
                placeholder="Search threats..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
            </div>
          </div>
          <select
            value={filterType}
            onChange={(e) => setFilterType(e.target.value)}
            className="px-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="all">All Types</option>
            <option value="IP">IP Addresses</option>
            <option value="DOMAIN">Domains</option>
            <option value="CVE">CVEs</option>
            <option value="HASH">File Hashes</option>
          </select>
        </div>
      </div>

      {/* Threat Intelligence Table */}
      <div className="bg-white rounded-lg shadow overflow-hidden mb-8">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold flex items-center gap-2">
            <Zap className="w-5 h-5 text-yellow-500" />
            Active Threat Indicators
          </h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Indicator</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Severity</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Confidence</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Source</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">First Seen</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              {filteredThreats.map((threat) => (
                <tr key={threat.id} className="hover:bg-gray-50 cursor-pointer" onClick={() => setSelectedThreat(threat)}>
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      {getTypeIcon(threat.type)}
                      <span className="text-sm font-mono">{threat.indicator}</span>
                    </div>
                  </td>
                  <td className="px-6 py-4">
                    <span className="px-2 py-1 bg-gray-100 rounded text-xs">{threat.type}</span>
                  </td>
                  <td className="px-6 py-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${getSeverityColor(threat.severity)}`}>
                      {threat.severity.toUpperCase()}
                    </span>
                  </td>
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      <div className="w-16 bg-gray-200 rounded-full h-2">
                        <div 
                          className="bg-blue-600 rounded-full h-2"
                          style={{ width: `${threat.confidence}%` }}
                        />
                      </div>
                      <span className="text-xs">{threat.confidence}%</span>
                    </div>
                  </td>
                  <td className="px-6 py-4 text-sm">{threat.source}</td>
                  <td className="px-6 py-4 text-sm">{new Date(threat.firstSeen).toLocaleDateString()}</td>
                  <td className="px-6 py-4">
                    <button className="text-blue-600 hover:text-blue-800">
                      <ExternalLink className="w-4 h-4" />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* CVEs Section */}
      <div className="bg-white rounded-lg shadow overflow-hidden">
        <div className="p-6 border-b">
          <h2 className="text-lg font-semibold flex items-center gap-2">
            <Shield className="w-5 h-5 text-red-500" />
            Critical Vulnerabilities (CVEs)
          </h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">CVE ID</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Description</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">CVSS Score</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Exploited</th>
                <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">Published</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              {cves.map((cve) => (
                <tr key={cve.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4">
                    <span className="font-mono text-sm font-semibold text-red-600">{cve.id}</span>
                  </td>
                  <td className="px-6 py-4 text-sm">{cve.description}</td>
                  <td className="px-6 py-4">
                    <span className={`font-bold ${getCVSSColor(cve.cvssScore)}`}>
                      {cve.cvssScore}
                    </span>
                  </td>
                  <td className="px-6 py-4">
                    {cve.exploited ? (
                      <span className="px-2 py-1 bg-red-100 text-red-800 rounded text-xs font-semibold">ACTIVE EXPLOIT</span>
                    ) : (
                      <span className="px-2 py-1 bg-green-100 text-green-800 rounded text-xs">No Known Exploit</span>
                    )}
                  </td>
                  <td className="px-6 py-4 text-sm">{new Date(cve.published).toLocaleDateString()}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Threat Details Modal */}
      {selectedThreat && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg p-6 max-w-lg w-full">
            <div className="flex justify-between items-center mb-4">
              <h2 className="text-xl font-semibold">Threat Intelligence Details</h2>
              <button onClick={() => setSelectedThreat(null)} className="text-gray-500 hover:text-gray-700 text-2xl">
                ×
              </button>
            </div>
            <div className="space-y-3">
              <div>
                <label className="text-sm font-medium text-gray-500">Indicator</label>
                <p className="text-lg font-mono">{selectedThreat.indicator}</p>
              </div>
              <div>
                <label className="text-sm font-medium text-gray-500">Type</label>
                <p>{selectedThreat.type}</p>
              </div>
              <div>
                <label className="text-sm font-medium text-gray-500">Severity</label>
                <p className={`inline-block px-2 py-1 rounded text-sm ${getSeverityColor(selectedThreat.severity)}`}>
                  {selectedThreat.severity.toUpperCase()}
                </p>
              </div>
              <div>
                <label className="text-sm font-medium text-gray-500">Description</label>
                <p className="text-gray-700">{selectedThreat.description}</p>
              </div>
              <div>
                <label className="text-sm font-medium text-gray-500">Tags</label>
                <div className="flex gap-2 mt-1">
                  {selectedThreat.tags.map((tag, idx) => (
                    <span key={idx} className="px-2 py-1 bg-gray-100 rounded text-xs">#{tag}</span>
                  ))}
                </div>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
