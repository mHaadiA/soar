import React from 'react';
import { Shield, CheckCircle, XCircle, AlertTriangle, Download } from 'lucide-react';

interface ComplianceReport {
  id: string;
  standard: string;
  status: 'compliant' | 'non-compliant' | 'partial';
  score: number;
  lastChecked: string;
}

const mockComplianceData: ComplianceReport[] = [
  { id: '1', standard: 'PCI DSS', status: 'partial', score: 85, lastChecked: '2024-02-15' },
  { id: '2', standard: 'HIPAA', status: 'compliant', score: 96, lastChecked: '2024-02-10' },
  { id: '3', standard: 'SOC2', status: 'partial', score: 78, lastChecked: '2024-02-01' },
  { id: '4', standard: 'GDPR', status: 'compliant', score: 94, lastChecked: '2024-02-14' },
];

export default function ComplianceReports() {
  const getStatusIcon = (status: string) => {
    switch (status) {
      case 'compliant': return <CheckCircle className="w-6 h-6 text-green-600" />;
      case 'non-compliant': return <XCircle className="w-6 h-6 text-red-600" />;
      default: return <AlertTriangle className="w-6 h-6 text-yellow-600" />;
    }
  };

  return (
    <div className="space-y-6">
      {mockComplianceData.map((report) => (
        <div key={report.id} className="bg-white rounded-lg shadow p-6">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-3">
              <Shield className="w-8 h-8 text-blue-600" />
              <div>
                <h3 className="text-lg font-semibold">{report.standard}</h3>
                <p className="text-sm text-gray-500">Last checked: {report.lastChecked}</p>
              </div>
            </div>
            {getStatusIcon(report.status)}
          </div>
          
          <div className="mb-4">
            <div className="flex justify-between mb-2">
              <span className="text-sm font-medium">Compliance Score</span>
              <span className="text-sm font-medium">{report.score}%</span>
            </div>
            <div className="w-full bg-gray-200 rounded-full h-2">
              <div 
                className="bg-blue-600 rounded-full h-2 transition-all duration-500"
                style={{ width: `${report.score}%` }}
              />
            </div>
          </div>
          
          <button className="w-full mt-2 px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors flex items-center justify-center gap-2">
            <Download className="w-4 h-4" />
            Download Report
          </button>
        </div>
      ))}
    </div>
  );
}
