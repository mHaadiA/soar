import React, { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { 
  AlertTriangle, Users, Clock, FileText, Send, 
  Bell, CheckCircle, XCircle, Activity, Shield,
  Mail, Phone, MessageCircle, Globe, Calendar,
  Download, Plus, Search, Filter, Eye
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import { StatusBadge } from '../components/ui/StatusBadge';
import toast from 'react-hot-toast';

interface Advisory {
  id: string;
  title: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  published: string;
  affected: string[];
  description: string;
  actions: string[];
  status: 'active' | 'monitoring' | 'resolved';
}

interface Incident {
  id: string;
  title: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  status: 'new' | 'investigating' | 'contained' | 'resolved';
  reportedAt: string;
  affectedSystems: string[];
  assignee: string;
}

const mockAdvisories: Advisory[] = [
  {
    id: 'CERT-2024-001',
    title: 'Critical RCE Vulnerability in Apache Log4j',
    severity: 'critical',
    published: '2024-02-01',
    affected: ['Apache Log4j 2.x', 'Spring Boot', 'Elasticsearch'],
    description: 'Remote code execution vulnerability affecting Log4j versions 2.0 to 2.14.1',
    actions: ['Update to version 2.17.0', 'Apply JVM arguments', 'Monitor for exploitation attempts'],
    status: 'active'
  },
  {
    id: 'CERT-2024-002',
    title: 'Active Exploitation of Zero-Day in Windows Print Spooler',
    severity: 'high',
    published: '2024-02-10',
    affected: ['Windows Server 2016-2022', 'Windows 10/11'],
    description: 'Privilege escalation vulnerability being actively exploited in the wild',
    actions: ['Disable Print Spooler service', 'Apply temporary workarounds', 'Monitor for exploit attempts'],
    status: 'active'
  }
];

const mockIncidents: Incident[] = [
  {
    id: 'INC-2024-001',
    title: 'SSH Brute Force Attack on Production Servers',
    severity: 'high',
    status: 'investigating',
    reportedAt: '2024-02-14T10:30:00',
    affectedSystems: ['web-server-01', 'web-server-02'],
    assignee: 'John Doe'
  },
  {
    id: 'INC-2024-002',
    title: 'Suspicious Network Traffic Detected',
    severity: 'medium',
    status: 'new',
    reportedAt: '2024-02-15T08:15:00',
    affectedSystems: ['firewall-01'],
    assignee: 'Unassigned'
  }
];

export default function CERT() {
  const [advisories, setAdvisories] = useState<Advisory[]>(mockAdvisories);
  const [incidents, setIncidents] = useState<Incident[]>(mockIncidents);
  const [selectedAdvisory, setSelectedAdvisory] = useState<Advisory | null>(null);
  const [showReportModal, setShowReportModal] = useState(false);

  const publishAdvisory = (advisory: Advisory) => {
    toast.success(`Advisory ${advisory.id} published to all subscribers`);
    // In production, this would send emails, push notifications, etc.
  };

  const updateIncidentStatus = (incidentId: string, status: Incident['status']) => {
    setIncidents(incidents.map(i => 
      i.id === incidentId ? { ...i, status } : i
    ));
    toast.success(`Incident ${incidentId} status updated to ${status}`);
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 p-6 lg:p-8">
      <motion.div initial={{ opacity: 0, y: -20 }} animate={{ opacity: 1, y: 0 }} className="mb-8">
        <div className="flex justify-between items-start">
          <div>
            <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 bg-clip-text text-transparent">
              CERT Operations Center
            </h1>
            <p className="text-gray-500 mt-2">Computer Emergency Response Team - Incident Coordination & Advisory</p>
          </div>
          <button 
            onClick={() => setShowReportModal(true)}
            className="px-4 py-2 bg-gradient-to-r from-red-600 to-red-700 text-white rounded-xl flex items-center gap-2 hover:shadow-lg transition-all"
          >
            <AlertTriangle className="w-4 h-4" />
            Report Incident
          </button>
        </div>
      </motion.div>

      {/* Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div><p className="text-gray-500 text-sm">Active Advisories</p><p className="text-2xl font-bold text-red-600">{advisories.filter(a => a.status === 'active').length}</p></div>
            <FileText className="w-8 h-8 text-red-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div><p className="text-gray-500 text-sm">Open Incidents</p><p className="text-2xl font-bold text-orange-600">{incidents.filter(i => i.status !== 'resolved').length}</p></div>
            <AlertTriangle className="w-8 h-8 text-orange-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div><p className="text-gray-500 text-sm">Subscribed Orgs</p><p className="text-2xl font-bold text-blue-600">156</p></div>
            <Users className="w-8 h-8 text-blue-500" />
          </div>
        </GlassCard>
        <GlassCard className="p-6">
          <div className="flex justify-between items-start">
            <div><p className="text-gray-500 text-sm">Response SLA</p><p className="text-2xl font-bold text-green-600">98.5%</p></div>
            <Clock className="w-8 h-8 text-green-500" />
          </div>
        </GlassCard>
      </div>

      {/* Advisories & Incidents Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
        {/* Security Advisories */}
        <GlassCard className="p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <Bell className="w-5 h-5 text-red-500" />
            Security Advisories
          </h2>
          <div className="space-y-4">
            {advisories.map((advisory) => (
              <div key={advisory.id} className="p-4 bg-gray-50 rounded-xl hover:shadow-md transition-all cursor-pointer" onClick={() => setSelectedAdvisory(advisory)}>
                <div className="flex justify-between items-start mb-2">
                  <div>
                    <span className="text-sm font-mono text-gray-500">{advisory.id}</span>
                    <h3 className="font-semibold mt-1">{advisory.title}</h3>
                  </div>
                  <StatusBadge status={advisory.severity} />
                </div>
                <p className="text-sm text-gray-600 mt-2">{advisory.description.substring(0, 100)}...</p>
                <div className="flex justify-between items-center mt-3">
                  <span className="text-xs text-gray-500">Published: {advisory.published}</span>
                  <button 
                    onClick={(e) => { e.stopPropagation(); publishAdvisory(advisory); }}
                    className="text-blue-600 text-sm hover:text-blue-800 flex items-center gap-1"
                  >
                    <Send className="w-3 h-3" /> Share
                  </button>
                </div>
              </div>
            ))}
          </div>
        </GlassCard>

        {/* Active Incidents */}
        <GlassCard className="p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <Activity className="w-5 h-5 text-orange-500" />
            Active Incidents
          </h2>
          <div className="space-y-4">
            {incidents.map((incident) => (
              <div key={incident.id} className="p-4 bg-gray-50 rounded-xl">
                <div className="flex justify-between items-start mb-2">
                  <div>
                    <span className="text-sm font-mono text-gray-500">{incident.id}</span>
                    <h3 className="font-semibold mt-1">{incident.title}</h3>
                  </div>
                  <StatusBadge status={incident.severity} />
                </div>
                <div className="flex gap-2 mt-2">
                  {incident.affectedSystems.map(system => (
                    <span key={system} className="px-2 py-0.5 bg-blue-100 text-blue-800 rounded text-xs">{system}</span>
                  ))}
                </div>
                <div className="flex justify-between items-center mt-3">
                  <div className="flex items-center gap-2 text-xs text-gray-500">
                    <Clock className="w-3 h-3" />
                    {new Date(incident.reportedAt).toLocaleString()}
                  </div>
                  <div className="flex gap-2">
                    <button 
                      onClick={() => updateIncidentStatus(incident.id, 'investigating')}
                      className="px-2 py-1 text-xs bg-yellow-100 text-yellow-800 rounded hover:bg-yellow-200"
                    >
                      Investigate
                    </button>
                    <button 
                      onClick={() => updateIncidentStatus(incident.id, 'contained')}
                      className="px-2 py-1 text-xs bg-blue-100 text-blue-800 rounded hover:bg-blue-200"
                    >
                      Contain
                    </button>
                    <button 
                      onClick={() => updateIncidentStatus(incident.id, 'resolved')}
                      className="px-2 py-1 text-xs bg-green-100 text-green-800 rounded hover:bg-green-200"
                    >
                      Resolve
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </GlassCard>
      </div>

      {/* Communication Channels */}
      <GlassCard className="p-6">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <MessageCircle className="w-5 h-5 text-green-500" />
          Communication Channels
        </h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div className="flex items-center gap-3 p-3 bg-gray-50 rounded-xl">
            <Mail className="w-5 h-5 text-blue-500" />
            <div>
              <div className="font-medium">Email Alerts</div>
              <div className="text-sm text-gray-500">cert@siemsoar.com</div>
            </div>
          </div>
          <div className="flex items-center gap-3 p-3 bg-gray-50 rounded-xl">
            <MessageCircle className="w-5 h-5 text-green-500" />
            <div>
              <div className="font-medium">Slack Channel</div>
              <div className="text-sm text-gray-500">#cert-incidents</div>
            </div>
          </div>
          <div className="flex items-center gap-3 p-3 bg-gray-50 rounded-xl">
            <Globe className="w-5 h-5 text-purple-500" />
            <div>
              <div className="font-medium">RSS Feed</div>
              <div className="text-sm text-gray-500">Subscribe to updates</div>
            </div>
          </div>
        </div>
      </GlassCard>

      {/* Advisory Modal */}
      <AnimatePresence>
        {selectedAdvisory && (
          <motion.div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50 p-4" onClick={() => setSelectedAdvisory(null)}>
            <motion.div className="bg-white rounded-2xl max-w-2xl w-full max-h-[80vh] overflow-y-auto" onClick={(e) => e.stopPropagation()}>
              <div className="p-6 border-b sticky top-0 bg-white">
                <div className="flex justify-between items-center">
                  <h2 className="text-xl font-bold">{selectedAdvisory.id}</h2>
                  <button onClick={() => setSelectedAdvisory(null)} className="p-2 hover:bg-gray-100 rounded-lg"><XCircle className="w-5 h-5" /></button>
                </div>
              </div>
              <div className="p-6 space-y-4">
                <h3 className="text-lg font-semibold">{selectedAdvisory.title}</h3>
                <StatusBadge status={selectedAdvisory.severity} />
                <div><label className="text-sm text-gray-500">Description</label><p className="mt-1">{selectedAdvisory.description}</p></div>
                <div><label className="text-sm text-gray-500">Affected Systems</label><div className="flex gap-2 mt-1">{selectedAdvisory.affected.map(a => <span key={a} className="px-2 py-1 bg-gray-100 rounded text-sm">{a}</span>)}</div></div>
                <div><label className="text-sm text-gray-500">Recommended Actions</label><ul className="list-disc list-inside mt-1 space-y-1">{selectedAdvisory.actions.map(action => <li key={action} className="text-sm">{action}</li>)}</ul></div>
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
