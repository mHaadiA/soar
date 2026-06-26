import React from 'react'
import { Plug, Shield, Database, Bell, MessageCircle, Mail, CheckCircle, XCircle } from 'lucide-react'

export default function Integrations() {
  const integrations = [
    { name: 'Wazuh', status: 'connected', icon: Shield },
    { name: 'TheHive', status: 'connected', icon: Database },
    { name: 'MISP', status: 'connected', icon: Bell },
    { name: 'Slack', status: 'disconnected', icon: MessageCircle },
    { name: 'Email', status: 'connected', icon: Mail },
  ]
  return (
    <div className="p-6"><h1 className="text-2xl font-bold text-gray-800 mb-6">Integrations</h1><div className="grid grid-cols-1 md:grid-cols-3 gap-6">{integrations.map((int, idx) => (<div key={idx} className="bg-white rounded-lg shadow p-6"><int.icon className="w-12 h-12 text-gray-600 mx-auto mb-4" /><h3 className="text-lg font-semibold text-center mb-2">{int.name}</h3><div className="text-center"><span className={`inline-flex items-center gap-1 px-2 py-1 rounded text-xs ${int.status === 'connected' ? 'bg-green-100 text-green-800' : 'bg-gray-100 text-gray-800'}`}>{int.status === 'connected' ? <CheckCircle className="w-3 h-3" /> : <XCircle className="w-3 h-3" />}{int.status}</span></div><button className="w-full mt-4 px-4 py-2 border rounded-lg hover:bg-gray-50">{int.status === 'connected' ? 'Configure' : 'Connect'}</button></div>))}</div></div>
  )
}
