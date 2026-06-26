import React, { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { 
  Shield, Search, Filter, Plus, Upload, Download, 
  AlertCircle, CheckCircle, Clock, Hash, Globe,
  Database, TrendingUp, BarChart3, Activity,
  FileText, Settings, Trash2, Edit, Eye,
  X, ChevronRight, RefreshCw, Bell
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import { StatusBadge } from '../components/ui/StatusBadge';
import toast from 'react-hot-toast';

interface IOC {
  id: string;
  type: 'ip' | 'domain' | 'url' | 'hash' | 'email' | 'filepath';
  value: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  confidence: number;
  source: string;
  tags: string[];
  firstSeen: string;
  lastSeen: string;
  tlp: 'red' | 'amber' | 'green' | 'white';
  description: string;
}

const mockIOCs: IOC[] = [
  {
    id: 'IOC-001',
    type: 'ip',
    value: '185.130.5.253',
    severity: 'critical',
    confidence: 95,
    source: 'AlienVault OTX',
    tags: ['apt', 'malware', 'c2'],
    firstSeen: '2024-02-01',
    lastSeen: '2024-02-15',
    tlp: 'red',
    description: 'Known C2 server for Emotet malware family'
  },
  {
    id: 'IOC-002',
    type: 'domain',
    value: 'evil-malware.com',
    severity: 'high',
    confidence: 88,
    source: 'VirusTotal',
    tags: ['phishing', 'fraud'],
    firstSeen: '2024-02-10',
    lastSeen: '2024-02-14',
    tlp: 'amber',
    description: 'Active phishing domain targeting financial institutions'
  },
  {
    id: 'IOC-003',
    type: 'hash',
    value: 'd41d8cd98f00b204e9800998ecf8427e',
    severity: 'critical',
    confidence: 98,
    source: 'MISP',
    tags: ['ransomware', 'lockbit'],
    firstSeen: '2024-02-05',
    lastSeen: '2024-02-15',
    tlp: 'red',
    description: 'Ransomware executable hash'
  },
  {
    id: 'IOC-004',
    type: 'url',
    value: 'https://malicious.site/payload.exe',
    severity: 'high',
    confidence: 85,
    source: 'URLhaus',
    tags: ['malware', 'download'],
    firstSeen: '2024-02-12',
    lastSeen: '2024-02-14',
    tlp: 'green',
    description: 'Malware distribution URL'
  }
];

export default function IOC() {
  const [iocs, setIocs] = useState<IOC[]>(mockIOCs);
  const [searchTerm, setSearchTerm] = useState('');
  const [filterType, setFilterType] = useState('all');
  const [filterSeverity, setFilterSeverity] = useState('all');
  const [selectedIOC, setSelectedIOC] = useState<IOC | null>(null);
  const [showAddModal, setShowAddModal] = useState(false);

  const stats = {
    total: iocs.length,
    critical: iocs.filter(i => i.severity === 'critical').length,
    high: iocs.filter(i => i.severity === 'high').length,
    activeToday: iocs.filter(i => new Date(i.lastSeen) > new Date(Date.now() - 24 * 3600000)).length
  };

  const getTypeIcon = (type: string) => {
    switch(type) {
      case 'ip': return <Globe className="w-4 h-4" />;
      case 'domain': return <Globe className="w-4 h-4" />;
      case 'hash': return <Hash className="w-4 h-4" />;
      default: return <FileText className="w-4 h-4" />;
    }
  };

  const getTLPColor = (tlp: string) => {
    switch(tlp) {
      case 'red': return 'bg-red-100 text-red-800';
      case 'amber': return 'bg-yellow-100 text-yellow-800';
      case 'green': return 'bg-green-100 text-green-800';
      default: return 'bg-gray-100 text-gray-800';
    }
  };

  const filteredIOCs = iocs.filter(ioc => {
    const matchesSearch = ioc.value.toLowerCase().includes(searchTerm.toLowerCase()) ||
                         ioc.description.toLowerCase().includes(searchTerm.toLowerCase());
    const matchesType = filterType === 'all' || ioc.type === filterType;
    const matchesSeverity = filterSeverity === 'all' || ioc.severity === filterSeverity;
    return matchesSearch && matchesType && matchesSeverity;
  });

  const exportIOCs = () => {
    const exportData = iocs.map(ioc => ({
      indicator: ioc.value,
      type: ioc.type,
      severity: ioc.severity,
      confidence: ioc.confidence,
      source: ioc.source,
      tags: ioc.tags.join(',')
    }));
    const blob = new Blob([JSON.stringify(exportData, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `ioc_export_${new Date().toISOString()}.json`;
    a.click();
    URL.revokeObjectURL(url);
    toast.success('IOCs exported successfully');
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 p-6 lg:p-8">
      {/* Header */}
      <motion.div initial={{ opacity: 0, y: -20 }} animate={{ opacity: 1, y: 0 }} className="mb-8">
        <div className="flex justify-between items-start">
          <div>
            <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 bg-clip-text text-transparent">
              Indicators of Compromise (IOC)
            </h1>
            <p className="text-gray-500 mt-2">STIX/TAXII compliant threat intelligence platform</p>
          </div>
          <div className="flex gap-3">
            <button 
              onClick={exportIOCs}
              className="px-4 py-2 bg-white border border-gray-200 rounded-xl flex items-center gap-2 hover:shadow-md transition-all"
            >
              <Download className="w-4 h-4" />
              Export STIX
            </button>
            <button 
              onClick={() => setShowAddModal(true)}
              className="px-4 py-2 bg-gradient-to-r from-blue-600 to-blue-700 text-white rounded-xl flex items-center gap-2 hover:shadow-lg transition-all"
            >
              <Plus className="w-4 h-4" />
              Add IOC
            </button>
          </div>
        </div>
      </motion.div>

      {/* Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-gray-500 text-sm">Total IOCs</p>
              <p className="text-2xl font-bold text-gray-900">{stats.total}</p>
            </div>
            <Database className="w-8 h-8 text-blue-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-gray-500 text-sm">Critical IOCs</p>
              <p className="text-2xl font-bold text-red-600">{stats.critical}</p>
            </div>
            <AlertCircle className="w-8 h-8 text-red-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-gray-500 text-sm">High Severity</p>
              <p className="text-2xl font-bold text-orange-600">{stats.high}</p>
            </div>
            <Activity className="w-8 h-8 text-orange-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-gray-500 text-sm">Active Today</p>
              <p className="text-2xl font-bold text-green-600">{stats.activeToday}</p>
            </div>
            <Clock className="w-8 h-8 text-green-500" />
          </div>
        </GlassCard>
      </div>

      {/* Filters */}
      <GlassCard className="p-6 mb-8">
        <div className="flex flex-wrap gap-4">
          <div className="flex-1 min-w-[200px]">
            <div className="relative">
              <Search className="absolute left-3 top-2.5 w-4 h-4 text-gray-400" />
              <input
                type="text"
                placeholder="Search IOCs..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-4 py-2 border border-gray-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
            </div>
          </div>
          <select
            value={filterType}
            onChange={(e) => setFilterType(e.target.value)}
            className="px-4 py-2 border border-gray-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="all">All Types</option>
            <option value="ip">IP Addresses</option>
            <option value="domain">Domains</option>
            <option value="hash">File Hashes</option>
            <option value="url">URLs</option>
          </select>
          <select
            value={filterSeverity}
            onChange={(e) => setFilterSeverity(e.target.value)}
            className="px-4 py-2 border border-gray-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="all">All Severities</option>
            <option value="critical">Critical</option>
            <option value="high">High</option>
            <option value="medium">Medium</option>
            <option value="low">Low</option>
          </select>
        </div>
      </GlassCard>

      {/* IOCs Table */}
      <GlassCard className="overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Type</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Indicator</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Severity</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Confidence</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">TLP</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Source</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Tags</th>
                <th className="px-6 py-4 text-left text-xs font-medium text-gray-500 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-200">
              <AnimatePresence>
                {filteredIOCs.map((ioc, idx) => (
                  <motion.tr
                    key={ioc.id}
                    initial={{ opacity: 0, x: -20 }}
                    animate={{ opacity: 1, x: 0 }}
                    transition={{ delay: idx * 0.05 }}
                    className="hover:bg-gray-50 cursor-pointer"
                    onClick={() => setSelectedIOC(ioc)}
                  >
                    <td className="px-6 py-4">
                      <div className="flex items-center gap-2">
                        {getTypeIcon(ioc.type)}
                        <span className="text-sm uppercase">{ioc.type}</span>
                      </div>
                    </td>
                    <td className="px-6 py-4 font-mono text-sm">{ioc.value}</td>
                    <td className="px-6 py-4">
                      <StatusBadge status={ioc.severity} />
                    </td>
                    <td className="px-6 py-4">
                      <div className="flex items-center gap-2">
                        <div className="w-16 bg-gray-200 rounded-full h-1.5">
                          <div className="bg-blue-600 rounded-full h-1.5" style={{ width: `${ioc.confidence}%` }}></div>
                        </div>
                        <span className="text-sm">{ioc.confidence}%</span>
                      </div>
                    </td>
                    <td className="px-6 py-4">
                      <span className={`px-2 py-1 rounded text-xs font-semibold ${getTLPColor(ioc.tlp)}`}>
                        {ioc.tlp.toUpperCase()}
                      </span>
                    </td>
                    <td className="px-6 py-4 text-sm">{ioc.source}</td>
                    <td className="px-6 py-4">
                      <div className="flex gap-1">
                        {ioc.tags.slice(0, 2).map(tag => (
                          <span key={tag} className="px-2 py-0.5 bg-gray-100 rounded text-xs">#{tag}</span>
                        ))}
                      </div>
                    </td>
                    <td className="px-6 py-4">
                      <button className="text-blue-600 hover:text-blue-800">
                        <Eye className="w-4 h-4" />
                      </button>
                    </td>
                  </motion.tr>
                ))}
              </AnimatePresence>
            </tbody>
          </table>
        </div>
      </GlassCard>

      {/* IOC Detail Modal */}
      <AnimatePresence>
        {selectedIOC && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50 p-4"
            onClick={() => setSelectedIOC(null)}
          >
            <motion.div
              initial={{ scale: 0.9, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              exit={{ scale: 0.9, opacity: 0 }}
              className="bg-white rounded-2xl max-w-2xl w-full max-h-[80vh] overflow-y-auto"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="p-6 border-b sticky top-0 bg-white">
                <div className="flex justify-between items-center">
                  <h2 className="text-xl font-bold">IOC Details</h2>
                  <button onClick={() => setSelectedIOC(null)} className="p-2 hover:bg-gray-100 rounded-lg">
                    <X className="w-5 h-5" />
                  </button>
                </div>
              </div>
              <div className="p-6 space-y-4">
                <div className="grid grid-cols-2 gap-4">
                  <div>
                    <label className="text-sm text-gray-500">Indicator Type</label>
                    <p className="font-medium">{selectedIOC.type.toUpperCase()}</p>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">Value</label>
                    <p className="font-mono text-sm">{selectedIOC.value}</p>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">Severity</label>
                    <StatusBadge status={selectedIOC.severity} />
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">TLP Classification</label>
                    <span className={`inline-block px-2 py-1 rounded text-xs font-semibold ${getTLPColor(selectedIOC.tlp)}`}>
                      {selectedIOC.tlp.toUpperCase()}
                    </span>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">Confidence Score</label>
                    <p>{selectedIOC.confidence}%</p>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">Source</label>
                    <p>{selectedIOC.source}</p>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">First Seen</label>
                    <p>{selectedIOC.firstSeen}</p>
                  </div>
                  <div>
                    <label className="text-sm text-gray-500">Last Seen</label>
                    <p>{selectedIOC.lastSeen}</p>
                  </div>
                </div>
                <div>
                  <label className="text-sm text-gray-500">Description</label>
                  <p className="mt-1">{selectedIOC.description}</p>
                </div>
                <div>
                  <label className="text-sm text-gray-500">Tags</label>
                  <div className="flex gap-2 mt-2">
                    {selectedIOC.tags.map(tag => (
                      <span key={tag} className="px-2 py-1 bg-gray-100 rounded text-sm">#{tag}</span>
                    ))}
                  </div>
                </div>
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
