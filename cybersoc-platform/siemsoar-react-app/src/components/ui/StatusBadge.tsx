import React from 'react';
import { motion } from 'framer-motion';

interface StatusBadgeProps {
  status: 'critical' | 'high' | 'medium' | 'low' | 'active' | 'inactive' | 'online' | 'offline';
  pulse?: boolean;
}

const statusConfig = {
  critical: { label: 'CRITICAL', color: 'bg-red-500', textColor: 'text-red-700', bgLight: 'bg-red-50' },
  high: { label: 'HIGH', color: 'bg-orange-500', textColor: 'text-orange-700', bgLight: 'bg-orange-50' },
  medium: { label: 'MEDIUM', color: 'bg-yellow-500', textColor: 'text-yellow-700', bgLight: 'bg-yellow-50' },
  low: { label: 'LOW', color: 'bg-green-500', textColor: 'text-green-700', bgLight: 'bg-green-50' },
  active: { label: 'ACTIVE', color: 'bg-green-500', textColor: 'text-green-700', bgLight: 'bg-green-50' },
  inactive: { label: 'INACTIVE', color: 'bg-gray-500', textColor: 'text-gray-700', bgLight: 'bg-gray-50' },
  online: { label: 'ONLINE', color: 'bg-green-500', textColor: 'text-green-700', bgLight: 'bg-green-50' },
  offline: { label: 'OFFLINE', color: 'bg-gray-500', textColor: 'text-gray-700', bgLight: 'bg-gray-50' },
};

export const StatusBadge: React.FC<StatusBadgeProps> = ({ status, pulse = false }) => {
  const config = statusConfig[status];
  
  return (
    <motion.div
      initial={{ scale: 0.8 }}
      animate={{ scale: 1 }}
      className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-semibold ${config.bgLight} ${config.textColor}`}
    >
      <div className={`relative w-1.5 h-1.5 rounded-full ${config.color}`}>
        {pulse && (
          <div className={`absolute inset-0 rounded-full ${config.color} animate-ping opacity-75`} />
        )}
      </div>
      {config.label}
    </motion.div>
  );
};
