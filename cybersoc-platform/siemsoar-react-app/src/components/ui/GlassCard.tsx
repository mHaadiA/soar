import React from 'react';
import { motion } from 'framer-motion';

interface GlassCardProps {
  children: React.ReactNode;
  className?: string;
  hover?: boolean;
  gradient?: boolean;
}

export const GlassCard: React.FC<GlassCardProps> = ({ 
  children, 
  className = '', 
  hover = true,
  gradient = false 
}) => {
  return (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.5 }}
      whileHover={hover ? { scale: 1.02, transition: { duration: 0.2 } } : {}}
      className={`relative overflow-hidden rounded-2xl ${
        gradient 
          ? 'bg-gradient-to-br from-blue-500/10 to-blue-600/10 border border-blue-500/20'
          : 'bg-white border border-gray-200/50 shadow-xl'
      } ${className}`}
    >
      <div className="absolute inset-0 bg-gradient-to-br from-transparent via-transparent to-black/5 pointer-events-none" />
      {children}
    </motion.div>
  );
};
