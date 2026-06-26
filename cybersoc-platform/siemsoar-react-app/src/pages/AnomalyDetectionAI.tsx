import React, { useState } from 'react';
import { motion } from 'framer-motion';
import toast from 'react-hot-toast';
import { 
  Brain, Activity, TrendingUp, AlertTriangle,
  BarChart3, LineChart, PieChart, Cpu,
  Zap, Shield, Bell, Clock, Target,
  CheckCircle, XCircle, Loader2
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import { StatusBadge } from '../components/ui/StatusBadge';
import { LineChart as RechartsLine, Line, Area, XAxis, YAxis, Tooltip, ResponsiveContainer, ScatterChart, Scatter, ZAxis } from 'recharts';

interface Anomaly {
  id: string;
  type: 'traffic' | 'behavior' | 'performance' | 'security';
  severity: 'critical' | 'high' | 'medium' | 'low';
  confidence: number;
  description: string;
  detectedAt: string;
  status: 'new' | 'investigating' | 'resolved';
  aiPrediction: string;
}

const mockAnomalies: Anomaly[] = [
  { id: 'ANOM-001', type: 'traffic', severity: 'high', confidence: 92, description: 'Unusual outbound traffic pattern detected', detectedAt: '2024-02-15T10:30:00', status: 'new', aiPrediction: 'Likely data exfiltration attempt' },
  { id: 'ANOM-002', type: 'behavior', severity: 'medium', confidence: 78, description: 'User behavior anomaly - off-hours access', detectedAt: '2024-02-15T08:15:00', status: 'investigating', aiPrediction: 'Possible compromised credentials' },
  { id: 'ANOM-003', type: 'performance', severity: 'low', confidence: 65, description: 'Database performance deviation', detectedAt: '2024-02-15T06:00:00', status: 'resolved', aiPrediction: 'Normal degradation, no threat' }
];

const baselineData = Array.from({ length: 24 }, (_, i) => ({
  hour: i,
  normal: Math.sin(i * Math.PI / 12) * 20 + 50 + Math.random() * 10,
  current: Math.sin(i * Math.PI / 12) * 20 + 50 + Math.random() * 20 + (i > 14 ? 30 : 0)
}));

export default function AnomalyDetectionAI() {
  const [anomalies, setAnomalies] = useState<Anomaly[]>(mockAnomalies);
  const [aiTraining, setAiTraining] = useState(false);

  const runAIAnalysis = () => {
    setAiTraining(true);
    setTimeout(() => {
      setAiTraining(false);
      toast.success('AI model analysis complete. 3 new patterns identified.');
    }, 3000);
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 p-6 lg:p-8">
      <motion.div initial={{ opacity: 0, y: -20 }} animate={{ opacity: 1, y: 0 }} className="mb-8">
        <div className="flex justify-between items-start">
          <div>
            <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 bg-clip-text text-transparent">
              AI-Powered Anomaly Detection
            </h1>
            <p className="text-gray-500 mt-2">Machine learning based behavioral analysis and threat detection</p>
          </div>
          <button 
            onClick={runAIAnalysis}
            disabled={aiTraining}
            className="px-4 py-2 bg-gradient-to-r from-purple-600 to-blue-600 text-white rounded-xl flex items-center gap-2 hover:shadow-lg transition-all"
          >
            {aiTraining ? <Loader2 className="w-4 h-4 animate-spin" /> : <Brain className="w-4 h-4" />}
            {aiTraining ? 'Analyzing...' : 'Run AI Analysis'}
          </button>
        </div>
      </motion.div>

      {/* AI Stats */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <div className="bg-white rounded-2xl shadow-lg p-6">
          <p className="text-gray-500 text-sm">ML Model Accuracy</p>
          <p className="text-2xl font-bold text-green-600">94.2%</p>
        </div>
        <div className="bg-white rounded-2xl shadow-lg p-6">
          <p className="text-gray-500 text-sm">Anomalies Detected (24h)</p>
          <p className="text-2xl font-bold text-orange-600">{anomalies.filter(a => a.status !== 'resolved').length}</p>
        </div>
        <div className="bg-white rounded-2xl shadow-lg p-6">
          <p className="text-gray-500 text-sm">False Positive Rate</p>
          <p className="text-2xl font-bold text-blue-600">2.3%</p>
        </div>
        <div className="bg-white rounded-2xl shadow-lg p-6">
          <p className="text-gray-500 text-sm">Training Data Size</p>
          <p className="text-2xl font-bold text-purple-600">1.2M</p>
        </div>
      </div>

      {/* Anomaly Detection Chart */}
      <div className="bg-white rounded-2xl shadow-lg p-6 mb-8">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2"><Brain className="w-5 h-5 text-purple-500" />Real-time Behavioral Baseline</h2>
        <ResponsiveContainer width="100%" height={300}>
          <RechartsLine data={baselineData}>
            <XAxis dataKey="hour" />
            <YAxis />
            <Tooltip />
            <Area type="monotone" dataKey="normal" stroke="#3B82F6" fill="#3B82F6" fillOpacity={0.1} name="Normal Baseline" />
            <Line type="monotone" dataKey="current" stroke="#EF4444" strokeWidth={2} dot={{ r: 4 }} name="Current Traffic" />
          </RechartsLine>
        </ResponsiveContainer>
      </div>

      {/* Anomalies List */}
      <div className="bg-white rounded-2xl shadow-lg p-6">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2"><AlertTriangle className="w-5 h-5 text-yellow-500" />Detected Anomalies</h2>
        <div className="space-y-4">
          {anomalies.map(anomaly => (
            <div key={anomaly.id} className="p-4 bg-gray-50 rounded-xl">
              <div className="flex justify-between items-start mb-2">
                <div><span className="text-sm font-mono text-gray-500">{anomaly.id}</span><h3 className="font-semibold mt-1">{anomaly.description}</h3></div>
                <StatusBadge status={anomaly.severity} />
              </div>
              <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mt-3 text-sm">
                <div><span className="text-gray-500">Type:</span> {anomaly.type}</div>
                <div><span className="text-gray-500">Confidence:</span> {anomaly.confidence}%</div>
                <div><span className="text-gray-500">Detected:</span> {new Date(anomaly.detectedAt).toLocaleString()}</div>
                <div><span className="text-gray-500">Status:</span> {anomaly.status}</div>
              </div>
              <div className="mt-2 p-2 bg-blue-50 rounded-lg text-sm"><span className="font-semibold">🤖 AI Prediction:</span> {anomaly.aiPrediction}</div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
