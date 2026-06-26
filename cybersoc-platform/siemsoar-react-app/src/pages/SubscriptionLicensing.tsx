import React, { useState } from 'react';
import { motion } from 'framer-motion';
import { 
  CreditCard, Shield, Users, Database, Zap, 
  CheckCircle, Crown, Star, TrendingUp,
  Calendar, Download, Settings, Bell,
  DollarSign, Package, Cloud, Lock
} from 'lucide-react';
import { GlassCard } from '../components/ui/GlassCard';
import toast from 'react-hot-toast';

interface Plan {
  id: string;
  name: string;
  price: number;
  period: 'monthly' | 'yearly';
  features: string[];
  limits: { users: number; agents: number; storage: string; support: string };
  popular?: boolean;
}

const plans: Plan[] = [
  {
    id: 'free',
    name: 'Community',
    price: 0,
    period: 'monthly',
    features: ['Up to 50 agents', 'Basic alerting', 'Community support', '7-day data retention'],
    limits: { users: 3, agents: 50, storage: '10GB', support: 'Community' }
  },
  {
    id: 'professional',
    name: 'Professional',
    price: 499,
    period: 'monthly',
    features: ['Up to 500 agents', 'Advanced alerting', 'Priority support', '30-day data retention', 'SLA monitoring', 'Custom dashboards'],
    limits: { users: 10, agents: 500, storage: '100GB', support: 'Priority' },
    popular: true
  },
  {
    id: 'enterprise',
    name: 'Enterprise',
    price: 1499,
    period: 'monthly',
    features: ['Unlimited agents', 'AI-powered detection', '24/7 enterprise support', '1-year data retention', 'Compliance reporting', 'Dedicated account manager', 'Custom integrations'],
    limits: { users: 'Unlimited', agents: 'Unlimited', storage: '1TB', support: 'Enterprise' }
  }
];

export default function SubscriptionLicensing() {
  const [currentPlan, setCurrentPlan] = useState('professional');
  const [billingCycle, setBillingCycle] = useState<'monthly' | 'yearly'>('monthly');

  const handleUpgrade = (planId: string) => {
    toast.success(`Upgrading to ${planId} plan...`);
    // In production, redirect to payment gateway
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-gray-50 via-white to-gray-100 p-6 lg:p-8">
      <motion.div initial={{ opacity: 0, y: -20 }} animate={{ opacity: 1, y: 0 }} className="mb-8 text-center">
        <h1 className="text-3xl lg:text-4xl font-bold bg-gradient-to-r from-gray-900 to-gray-600 bg-clip-text text-transparent">
          Subscription & Licensing
        </h1>
        <p className="text-gray-500 mt-2">Choose the perfect plan for your organization</p>
      </motion.div>

      {/* Billing Toggle */}
      <div className="flex justify-center mb-8">
        <div className="bg-white p-1 rounded-xl shadow-sm inline-flex">
          <button
            onClick={() => setBillingCycle('monthly')}
            className={`px-6 py-2 rounded-lg transition-all ${billingCycle === 'monthly' ? 'bg-blue-600 text-white shadow-md' : 'text-gray-600'}`}
          >
            Monthly
          </button>
          <button
            onClick={() => setBillingCycle('yearly')}
            className={`px-6 py-2 rounded-lg transition-all ${billingCycle === 'yearly' ? 'bg-blue-600 text-white shadow-md' : 'text-gray-600'}`}
          >
            Yearly (Save 20%)
          </button>
        </div>
      </div>

      {/* Plans Grid */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-8 max-w-6xl mx-auto mb-12">
        {plans.map((plan, idx) => (
          <motion.div
            key={plan.id}
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: idx * 0.1 }}
          >
            <GlassCard className={`relative p-6 ${plan.popular ? 'border-2 border-blue-500 shadow-xl' : ''}`}>
              {plan.popular && (
                <div className="absolute -top-3 left-1/2 transform -translate-x-1/2">
                  <div className="bg-gradient-to-r from-blue-600 to-blue-700 text-white text-xs font-semibold px-3 py-1 rounded-full">
                    MOST POPULAR
                  </div>
                </div>
              )}
              <div className="text-center mb-6">
                {plan.id === 'enterprise' ? <Crown className="w-12 h-12 text-yellow-500 mx-auto mb-3" /> : 
                 plan.id === 'professional' ? <Star className="w-12 h-12 text-blue-500 mx-auto mb-3" /> :
                 <Shield className="w-12 h-12 text-gray-500 mx-auto mb-3" />}
                <h2 className="text-2xl font-bold">{plan.name}</h2>
                <div className="mt-3">
                  <span className="text-3xl font-bold">${plan.price}</span>
                  <span className="text-gray-500">/{billingCycle === 'monthly' ? 'mo' : 'yr'}</span>
                </div>
              </div>
              <div className="space-y-3 mb-6">
                {plan.features.map((feature, i) => (
                  <div key={i} className="flex items-center gap-2 text-sm">
                    <CheckCircle className="w-4 h-4 text-green-500 flex-shrink-0" />
                    <span>{feature}</span>
                  </div>
                ))}
              </div>
              <button
                onClick={() => handleUpgrade(plan.name)}
                className={`w-full py-3 rounded-xl font-semibold transition-all ${currentPlan === plan.id ? 'bg-green-600 text-white hover:bg-green-700' : 'bg-blue-600 text-white hover:bg-blue-700'}`}
              >
                {currentPlan === plan.id ? 'Current Plan' : 'Upgrade'}
              </button>
            </GlassCard>
          </motion.div>
        ))}
      </div>

      {/* Current Usage */}
      <GlassCard className="p-6 max-w-4xl mx-auto">
        <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
          <TrendingUp className="w-5 h-5 text-blue-500" />
          Current Usage & Limits
        </h2>
        <div className="space-y-4">
          <div>
            <div className="flex justify-between mb-1"><span>Agents Used</span><span>142 / 500</span></div>
            <div className="w-full bg-gray-200 rounded-full h-2"><div className="bg-green-600 rounded-full h-2" style={{ width: '28%' }}></div></div>
          </div>
          <div>
            <div className="flex justify-between mb-1"><span>Storage Used</span><span>45 GB / 100 GB</span></div>
            <div className="w-full bg-gray-200 rounded-full h-2"><div className="bg-blue-600 rounded-full h-2" style={{ width: '45%' }}></div></div>
          </div>
          <div>
            <div className="flex justify-between mb-1"><span>API Calls</span><span>12,345 / 100,000</span></div>
            <div className="w-full bg-gray-200 rounded-full h-2"><div className="bg-purple-600 rounded-full h-2" style={{ width: '12%' }}></div></div>
          </div>
        </div>
      </GlassCard>
    </div>
  );
}
