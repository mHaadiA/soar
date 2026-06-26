import React from 'react';
import { Shield, TrendingUp, CheckCircle, AlertTriangle } from 'lucide-react';

export default function SecurityPosture() {
  return (
    <div className="p-6">
      <h1 className="text-2xl font-semibold text-gray-900">Security Posture</h1>
      <p className="text-gray-600 mt-1">Overall security health and maturity assessment</p>
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mt-8">
        <div className="bg-white rounded-lg shadow p-6">
          <div className="text-center">
            <div className="text-4xl font-bold text-green-600">78%</div>
            <div className="text-sm text-gray-600 mt-2">Overall Security Score</div>
            <div className="mt-4 w-full bg-gray-200 rounded-full h-2">
              <div className="bg-green-600 rounded-full h-2" style={{ width: '78%' }}></div>
            </div>
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <h3 className="font-semibold mb-3">Security Controls</h3>
          <div className="space-y-2">
            <div className="flex justify-between text-sm">
              <span>Endpoint Protection</span>
              <span className="text-green-600">85%</span>
            </div>
            <div className="flex justify-between text-sm">
              <span>Network Security</span>
              <span className="text-green-600">92%</span>
            </div>
            <div className="flex justify-between text-sm">
              <span>Access Control</span>
              <span className="text-yellow-600">68%</span>
            </div>
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <h3 className="font-semibold mb-3">Recent Improvements</h3>
          <div className="space-y-2 text-sm">
            <div className="flex items-center gap-2">
              <CheckCircle className="w-4 h-4 text-green-600" />
              <span>MFA Implemented</span>
            </div>
            <div className="flex items-center gap-2">
              <CheckCircle className="w-4 h-4 text-green-600" />
              <span>SIEM Upgraded</span>
            </div>
            <div className="flex items-center gap-2">
              <AlertTriangle className="w-4 h-4 text-yellow-600" />
              <span>Pending: Patch Management</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
