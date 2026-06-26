import React, { useState } from 'react'
import { FileText, Shield, Download, CheckCircle, XCircle, AlertTriangle } from 'lucide-react'

export default function ComplianceReports() {
  const [reports] = useState([
    { standard: 'PCI DSS', status: 'partial', score: 85, lastRun: '2024-02-15', requirements: 12 },
    { standard: 'HIPAA', status: 'compliant', score: 96, lastRun: '2024-02-10', requirements: 8 },
    { standard: 'SOC2', status: 'partial', score: 78, lastRun: '2024-02-01', requirements: 15 },
    { standard: 'GDPR', status: 'compliant', score: 94, lastRun: '2024-02-14', requirements: 10 },
  ])

  return (
    <div className="p-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold text-gray-800">Compliance Reports</h1>
        <p className="text-gray-600">Security compliance monitoring and reporting</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        {reports.map((report) => (
          <div key={report.standard} className="bg-white rounded-lg shadow p-6">
            <div className="flex justify-between items-start mb-4">
              <Shield className="w-8 h-8 text-blue-600" />
              <span className={`px-2 py-1 rounded text-xs font-semibold ${report.status === 'compliant' ? 'bg-green-100 text-green-800' : 'bg-yellow-100 text-yellow-800'}`}>{report.status}</span>
            </div>
            <h3 className="text-lg font-semibold mb-2">{report.standard}</h3>
            <div className="mb-3"><div className="text-2xl font-bold">{report.score}%</div><div className="text-sm text-gray-500">Compliance Score</div></div>
            <div className="text-sm text-gray-500 mb-4">Last run: {report.lastRun}</div>
            <button className="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 flex items-center justify-center gap-2"><Download className="w-4 h-4" />Generate Report</button>
          </div>
        ))}
      </div>

      <div className="bg-white rounded-lg shadow p-6">
        <h2 className="text-lg font-semibold mb-4">Compliance Summary</h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div className="text-center p-4 bg-green-50 rounded-lg"><div className="text-2xl font-bold text-green-600">2</div><div>Fully Compliant</div></div>
          <div className="text-center p-4 bg-yellow-50 rounded-lg"><div className="text-2xl font-bold text-yellow-600">2</div><div>Partially Compliant</div></div>
          <div className="text-center p-4 bg-blue-50 rounded-lg"><div className="text-2xl font-bold text-blue-600">88%</div><div>Average Score</div></div>
        </div>
      </div>
    </div>
  )
}
