import React from 'react';
import { Search, FileText, Clock, Database } from 'lucide-react';

export default function ForensicAnalysis() {
  return (
    <div className="p-6">
      <h1 className="text-2xl font-semibold text-gray-900">Forensic Analysis</h1>
      <p className="text-gray-600 mt-1">Digital forensics and incident investigation tools</p>
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mt-8">
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <Search className="w-5 h-5" />
            Artifact Analysis
          </h2>
          <div className="space-y-3">
            <div className="p-3 bg-gray-50 rounded">
              <div className="font-medium">Memory Dump Analysis</div>
              <div className="text-sm text-gray-500">Last analysis: 2 hours ago</div>
            </div>
            <div className="p-3 bg-gray-50 rounded">
              <div className="font-medium">File System Timeline</div>
              <div className="text-sm text-gray-500">1,234 events recorded</div>
            </div>
          </div>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <Database className="w-5 h-5" />
            IOC Search
          </h2>
          <div className="flex gap-2">
            <input type="text" placeholder="Enter IOC (hash, IP, domain)..." className="flex-1 px-3 py-2 border rounded-lg" />
            <button className="px-4 py-2 bg-blue-600 text-white rounded-lg">Search</button>
          </div>
        </div>
      </div>
    </div>
  );
}
