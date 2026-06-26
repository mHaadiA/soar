import React from 'react';
import { 
  Shield, 
  Database, 
  Cloud, 
  Bell, 
  MessageCircle,
  Mail,
  Webhook,
  CheckCircle
} from 'lucide-react';

export default function Integrations() {
  const integrations = [
    { name: 'Wazuh', status: 'connected', icon: Shield },
    { name: 'TheHive', status: 'connected', icon: Database },
    { name: 'MISP', status: 'connected', icon: Cloud },
    { name: 'Slack', status: 'disconnected', icon: MessageCircle },
    { name: 'Email', status: 'connected', icon: Mail },
    { name: 'Webhook', status: 'pending', icon: Webhook },
  ];

  return (
    <div className="p-6">
      <h1 className="text-2xl font-semibold text-gray-900">Integrations</h1>
      <p className="text-gray-600 mt-1">Connect external services and tools</p>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mt-8">
        {integrations.map((integration, idx) => (
          <div key={idx} className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between mb-4">
              <integration.icon className="w-8 h-8 text-gray-600" />
              <span className={`px-2 py-1 rounded text-xs font-semibold ${
                integration.status === 'connected' ? 'bg-green-100 text-green-800' :
                integration.status === 'pending' ? 'bg-yellow-100 text-yellow-800' :
                'bg-gray-100 text-gray-800'
              }`}>
                {integration.status}
              </span>
            </div>
            <h3 className="text-lg font-semibold mb-2">{integration.name}</h3>
            <button className="w-full mt-4 px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors">
              {integration.status === 'connected' ? 'Configure' : 'Connect'}
            </button>
          </div>
        ))}
      </div>
    </div>
  );
}
