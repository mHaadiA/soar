import React from 'react';
import { wazuhApi } from '../services/wazuhApi';

const Monitoring = () => {
  return (
    <div className="bg-slate-800 p-8 rounded-xl border border-slate-700">
      <h2 className="text-2xl font-bold mb-4">Monitoring Module</h2>
      <p className="text-slate-400">Connected to Wazuh API. Data loading logic implemented in services/wazuhApi.js.</p>
      <div className="mt-6 p-4 bg-slate-900 rounded border border-slate-700">
        <code className="text-sm text-green-400">Status: Waiting for API Configuration in .env</code>
      </div>
    </div>
  );
};

export default Monitoring;
