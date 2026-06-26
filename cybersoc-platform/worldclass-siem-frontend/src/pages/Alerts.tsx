import React, { useState } from 'react';
import { Plus, Edit, Trash2, Bell, BellOff, Search, Filter, Power } from 'lucide-react';
import toast from 'react-hot-toast';

interface AlertRule {
  id: string;
  name: string;
  description: string;
  severity: 'critical' | 'high' | 'medium' | 'low';
  condition: string;
  enabled: boolean;
  actions: string[];
  createdAt: string;
}

const mockRules: AlertRule[] = [
  {
    id: '1',
    name: 'SSH Brute Force Detection',
    description: 'Alert when multiple failed SSH login attempts occur',
    severity: 'high',
    condition: 'failed_ssh_attempts > 10',
    enabled: true,
    actions: ['email', 'webhook'],
    createdAt: '2024-01-15'
  },
  {
    id: '2',
    name: 'Malware Signature Match',
    description: 'Detect known malware signatures',
    severity: 'critical',
    condition: 'malware_signature = true',
    enabled: true,
    actions: ['email', 'slack', 'thehive'],
    createdAt: '2024-01-20'
  },
  {
    id: '3',
    name: 'Suspicious Process',
    description: 'Detect suspicious processes running',
    severity: 'medium',
    condition: 'process_name IN ("miner", "crypt")',
    enabled: false,
    actions: ['email'],
    createdAt: '2024-02-01'
  }
];

export default function Alerts() {
  const [rules, setRules] = useState<AlertRule[]>(mockRules);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [newRule, setNewRule] = useState({
    name: '',
    description: '',
    severity: 'medium' as const,
    condition: '',
    actions: [] as string[]
  });

  const toggleRule = (ruleId: string) => {
    setRules(rules.map(rule => 
      rule.id === ruleId ? { ...rule, enabled: !rule.enabled } : rule
    ));
    toast.success('Rule status updated');
  };

  const deleteRule = (ruleId: string) => {
    if (confirm('Are you sure you want to delete this rule?')) {
      setRules(rules.filter(rule => rule.id !== ruleId));
      toast.success('Rule deleted');
    }
  };

  const getSeverityColor = (severity: string) => {
    switch (severity) {
      case 'critical': return 'bg-red-100 text-red-800';
      case 'high': return 'bg-orange-100 text-orange-800';
      case 'medium': return 'bg-yellow-100 text-yellow-800';
      default: return 'bg-blue-100 text-blue-800';
    }
  };

  const filteredRules = rules.filter(rule =>
    rule.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
    rule.description.toLowerCase().includes(searchTerm.toLowerCase())
  );

  return (
    <div className="p-6">
      <div className="flex justify-between items-center mb-8">
        <div>
          <h1 className="text-2xl font-semibold text-gray-900">Alert Rules</h1>
          <p className="text-gray-600 mt-1">Create and manage custom alert rules</p>
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="bg-blue-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-blue-700"
        >
          <Plus className="w-5 h-5" />
          New Rule
        </button>
      </div>

      {/* Search Bar */}
      <div className="mb-6">
        <div className="relative max-w-md">
          <Search className="absolute left-3 top-2.5 w-5 h-5 text-gray-400" />
          <input
            type="text"
            placeholder="Search rules..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
      </div>

      {/* Rules Grid */}
      <div className="grid grid-cols-1 gap-4">
        {filteredRules.map((rule) => (
          <div key={rule.id} className="bg-white rounded-lg shadow p-6">
            <div className="flex justify-between items-start">
              <div className="flex-1">
                <div className="flex items-center gap-3 mb-2">
                  <h3 className="text-lg font-semibold text-gray-900">{rule.name}</h3>
                  <span className={`px-2 py-1 rounded text-xs font-semibold ${getSeverityColor(rule.severity)}`}>
                    {rule.severity.toUpperCase()}
                  </span>
                  <span className={`px-2 py-1 rounded text-xs font-semibold ${rule.enabled ? 'bg-green-100 text-green-800' : 'bg-gray-100 text-gray-800'}`}>
                    {rule.enabled ? 'ENABLED' : 'DISABLED'}
                  </span>
                </div>
                <p className="text-gray-600 mb-2">{rule.description}</p>
                <div className="mb-2">
                  <span className="text-sm font-medium text-gray-700">Condition:</span>
                  <code className="ml-2 px-2 py-1 bg-gray-100 rounded text-sm">{rule.condition}</code>
                </div>
                <div>
                  <span className="text-sm font-medium text-gray-700">Actions:</span>
                  <div className="flex gap-2 mt-1">
                    {rule.actions.map((action, idx) => (
                      <span key={idx} className="px-2 py-1 bg-blue-100 text-blue-800 rounded text-xs">
                        {action}
                      </span>
                    ))}
                  </div>
                </div>
              </div>
              <div className="flex gap-2">
                <button
                  onClick={() => toggleRule(rule.id)}
                  className={`p-2 rounded-lg transition-colors ${rule.enabled ? 'text-green-600 hover:bg-green-50' : 'text-gray-400 hover:bg-gray-50'}`}
                >
                  {rule.enabled ? <Bell className="w-5 h-5" /> : <BellOff className="w-5 h-5" />}
                </button>
                <button
                  onClick={() => deleteRule(rule.id)}
                  className="p-2 text-red-600 hover:bg-red-50 rounded-lg transition-colors"
                >
                  <Trash2 className="w-5 h-5" />
                </button>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Create Rule Modal */}
      {showCreateModal && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg p-6 max-w-lg w-full">
            <h2 className="text-xl font-semibold mb-4">Create Alert Rule</h2>
            <div className="space-y-4">
              <input
                type="text"
                placeholder="Rule Name"
                value={newRule.name}
                onChange={(e) => setNewRule({ ...newRule, name: e.target.value })}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg"
              />
              <textarea
                placeholder="Description"
                value={newRule.description}
                onChange={(e) => setNewRule({ ...newRule, description: e.target.value })}
                rows={3}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg"
              />
              <select
                value={newRule.severity}
                onChange={(e) => setNewRule({ ...newRule, severity: e.target.value as any })}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg"
              >
                <option value="low">Low</option>
                <option value="medium">Medium</option>
                <option value="high">High</option>
                <option value="critical">Critical</option>
              </select>
              <input
                type="text"
                placeholder="Condition (e.g., failed_login > 5)"
                value={newRule.condition}
                onChange={(e) => setNewRule({ ...newRule, condition: e.target.value })}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg"
              />
            </div>
            <div className="flex justify-end gap-3 mt-6">
              <button
                onClick={() => setShowCreateModal(false)}
                className="px-4 py-2 border rounded-lg"
              >
                Cancel
              </button>
              <button
                onClick={() => {
                  if (newRule.name && newRule.condition) {
                    setRules([{
                      id: String(rules.length + 1),
                      ...newRule,
                      enabled: true,
                      actions: ['email'],
                      createdAt: new Date().toISOString()
                    }, ...rules]);
                    setShowCreateModal(false);
                    setNewRule({ name: '', description: '', severity: 'medium', condition: '', actions: [] });
                    toast.success('Rule created');
                  }
                }}
                className="px-4 py-2 bg-blue-600 text-white rounded-lg"
              >
                Create Rule
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
