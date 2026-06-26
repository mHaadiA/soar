/*
  # CyberSOC SIEM/SOAR Database Schema

  1. Tables
    - assets: IT assets (servers, workstations, databases, cloud resources)
    - threat_events: Security events and threats detected
    - honeypots: Deception technology honeypots
    - threat_intelligence: Threat intelligence IOCs
    - integrations: Security tool integrations
    - cloud_resources: Cloud infrastructure resources
    
  2. Security
    - Enable RLS on all tables
    - Allow authenticated users to view and manage all data
*/

-- Assets table
CREATE TABLE IF NOT EXISTS assets (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  ip TEXT,
  status TEXT DEFAULT 'online',
  risk_score INTEGER DEFAULT 0,
  last_seen TIMESTAMPTZ DEFAULT NOW(),
  os TEXT,
  location TEXT,
  owner TEXT,
  criticality TEXT DEFAULT 'medium',
  vulnerabilities INTEGER DEFAULT 0,
  metadata JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE assets ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON assets
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Threat events table
CREATE TABLE IF NOT EXISTS threat_events (
  id SERIAL PRIMARY KEY,
  timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  severity TEXT NOT NULL,
  type TEXT NOT NULL,
  source TEXT,
  destination TEXT,
  description TEXT,
  status TEXT DEFAULT 'active',
  indicators JSONB DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE threat_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON threat_events
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Honeypots table
CREATE TABLE IF NOT EXISTS honeypots (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  status TEXT DEFAULT 'active',
  interactions INTEGER DEFAULT 0,
  last_activity TIMESTAMPTZ DEFAULT NOW(),
  location_x FLOAT DEFAULT 0,
  location_y FLOAT DEFAULT 0,
  location_z FLOAT DEFAULT 0,
  attackers JSONB DEFAULT '[]'::jsonb,
  techniques JSONB DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE honeypots ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON honeypots
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Threat intelligence table
CREATE TABLE IF NOT EXISTS threat_intelligence (
  id SERIAL PRIMARY KEY,
  ioc TEXT NOT NULL UNIQUE,
  type TEXT NOT NULL,
  confidence INTEGER DEFAULT 50,
  severity TEXT DEFAULT 'medium',
  source TEXT,
  first_seen TIMESTAMPTZ DEFAULT NOW(),
  last_seen TIMESTAMPTZ DEFAULT NOW(),
  tags JSONB DEFAULT '[]'::jsonb,
  campaign TEXT,
  attribution TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE threat_intelligence ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON threat_intelligence
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Integrations table
CREATE TABLE IF NOT EXISTS integrations (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  vendor TEXT,
  status TEXT DEFAULT 'inactive',
  last_sync TIMESTAMPTZ,
  events_received INTEGER DEFAULT 0,
  health_score INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE integrations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON integrations
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Cloud resources table
CREATE TABLE IF NOT EXISTS cloud_resources (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  provider TEXT NOT NULL,
  region TEXT,
  status TEXT DEFAULT 'running',
  security_score INTEGER DEFAULT 0,
  compliance JSONB DEFAULT '[]'::jsonb,
  tags JSONB DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE cloud_resources ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow all for authenticated users" ON cloud_resources
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Insert sample data
INSERT INTO assets (name, type, ip, status, risk_score, os, location, owner, criticality, vulnerabilities) VALUES
('DC-Primary-01', 'server', '10.0.0.1', 'online', 85, 'Windows Server 2022', 'Data Center A', 'IT Ops', 'critical', 3),
('Prod-Database', 'database', '10.0.0.12', 'online', 95, 'Linux Ubuntu 22.04', 'AWS us-east-1', 'DB Team', 'critical', 7),
('Finance-Workstation', 'workstation', '192.168.1.50', 'online', 45, 'Windows 11', 'Finance Floor 3', 'Finance', 'high', 2)
ON CONFLICT DO NOTHING;

INSERT INTO threat_events (timestamp, severity, type, source, destination, description, status, indicators) VALUES
(NOW() - INTERVAL '5 minutes', 'critical', 'APT Attack', '192.168.1.45', '10.0.0.12', 'APT29 lateral movement detected', 'investigating', '["Cobalt Strike", "Credential Theft"]'::jsonb),
(NOW() - INTERVAL '10 minutes', 'high', 'Cloud Breach', '203.0.113.15', 'aws-s3-bucket', 'Unauthorized S3 access detected', 'active', '["Data Exfiltration", "Cloud Misconfiguration"]'::jsonb),
(NOW() - INTERVAL '15 minutes', 'medium', 'IoT Botnet', '172.16.0.100', '185.220.101.0', 'Mirai botnet activity', 'resolved', '["IoT Compromise", "DDoS"]'::jsonb)
ON CONFLICT DO NOTHING;

INSERT INTO honeypots (name, type, status, interactions, last_activity, location_x, location_y, location_z, attackers, techniques) VALUES
('SSH-Honeypot-DMZ', 'ssh', 'triggered', 147, NOW() - INTERVAL '3 minutes', 2, 0, -3, '["203.0.113.15", "185.220.101.42"]'::jsonb, '["Brute Force", "Dictionary Attack"]'::jsonb),
('Web-Decoy', 'web', 'active', 89, NOW() - INTERVAL '60 minutes', -4, 1, 2, '["192.0.2.15"]'::jsonb, '["SQL Injection", "XSS"]'::jsonb),
('SCADA-Trap', 'scada', 'active', 23, NOW() - INTERVAL '120 minutes', 1, -2, 4, '["185.220.101.99"]'::jsonb, '["Modbus Exploitation"]'::jsonb)
ON CONFLICT DO NOTHING;

INSERT INTO threat_intelligence (ioc, type, confidence, severity, source, first_seen, last_seen, tags, campaign, attribution) VALUES
('185.220.101.182', 'ip', 95, 'critical', 'CrowdStrike', NOW() - INTERVAL '2 days', NOW() - INTERVAL '1 hour', '["APT29", "State-Sponsored"]'::jsonb, 'SolarWinds', 'Russian Federation'),
('evil-c2.com', 'domain', 88, 'high', 'Recorded Future', NOW() - INTERVAL '1 day', NOW() - INTERVAL '30 minutes', '["Malware", "C2"]'::jsonb, 'Dridex', 'Evil Corp')
ON CONFLICT (ioc) DO NOTHING;

INSERT INTO integrations (name, type, vendor, status, last_sync, events_received, health_score) VALUES
('Sangfor EDR', 'edr', 'sangfor', 'connected', NOW() - INTERVAL '1 minute', 15420, 98),
('Fortinet FortiGate', 'firewall', 'fortinet', 'connected', NOW() - INTERVAL '2 minutes', 45672, 92),
('Sangfor HCI', 'hci', 'sangfor', 'connected', NOW() - INTERVAL '45 seconds', 3421, 97)
ON CONFLICT DO NOTHING;

INSERT INTO cloud_resources (name, type, provider, region, status, security_score, compliance, tags) VALUES
('Production-Web', 'ec2', 'aws', 'us-east-1', 'running', 85, '[{"framework":"iso27001","status":"compliant","score":92}]'::jsonb, '["production", "web"]'::jsonb),
('HCI-Cluster', 'storage', 'sangfor', 'on-premises', 'running', 92, '[{"framework":"iso27001","status":"compliant","score":95}]'::jsonb, '["hci", "critical"]'::jsonb)
ON CONFLICT DO NOTHING;
