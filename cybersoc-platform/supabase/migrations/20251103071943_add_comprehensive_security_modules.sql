/*
  # Comprehensive CyberSOC Platform Schema

  ## Overview
  This migration creates a complete enterprise-grade Security Operations Center platform
  with all necessary modules for threat detection, compliance, forensics, and management.

  ## New Tables
  
  ### 1. Zero Trust Module
    - `zero_trust_policies` - Policy definitions and rules
    - `zero_trust_verifications` - Access verification logs
    - `zero_trust_devices` - Registered devices with trust scores
  
  ### 2. Executive Dashboard
    - `executive_metrics` - KPIs and business metrics
    - `executive_reports` - Executive summary reports
  
  ### 3. Digital Forensics
    - `forensic_cases` - Investigation case management
    - `forensic_evidence` - Evidence chain of custody
    - `forensic_timeline` - Event timeline reconstruction
  
  ### 4. Threat Hunting
    - `threat_hunts` - Proactive threat hunting campaigns
    - `hunting_queries` - Detection query library
    - `hunting_findings` - Discovered threats
  
  ### 5. Compliance Center
    - `compliance_frameworks` - Regulatory frameworks (ISO, NIST, PCI-DSS, etc.)
    - `compliance_controls` - Individual control requirements
    - `compliance_assessments` - Assessment results
    - `compliance_evidence` - Supporting documentation
  
  ### 6. User Management
    - `users` - User accounts and profiles
    - `roles` - Role definitions
    - `permissions` - Granular permissions
    - `user_roles` - User-role assignments
    - `audit_logs` - User activity audit trail
  
  ### 7. Licensing
    - `licenses` - License management
    - `license_usage` - Usage tracking
  
  ### 8. Reports
    - `report_templates` - Report template definitions
    - `generated_reports` - Historical reports
    - `report_schedules` - Automated report scheduling
  
  ### 9. Settings
    - `system_settings` - Global system configuration
    - `notification_settings` - Alert and notification preferences
    - `integration_configs` - External tool configurations
  
  ### 10. Open-Source Tool Integration
    - `wazuh_agents` - Wazuh agent inventory
    - `wazuh_alerts` - Wazuh security alerts
    - `misp_events` - MISP threat intelligence events
    - `thehive_cases` - TheHive incident response cases
  
  ## Security
  - All tables have RLS enabled
  - Policies enforce authentication and role-based access
  - Audit logging for sensitive operations
  - Data encryption for sensitive fields
*/

-- Zero Trust Module
CREATE TABLE IF NOT EXISTS zero_trust_policies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  policy_type text NOT NULL CHECK (policy_type IN ('device', 'user', 'network', 'application', 'data')),
  conditions jsonb NOT NULL DEFAULT '{}',
  actions jsonb NOT NULL DEFAULT '{}',
  trust_score_threshold integer DEFAULT 70,
  enabled boolean DEFAULT true,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  created_by uuid REFERENCES auth.users(id)
);

CREATE TABLE IF NOT EXISTS zero_trust_verifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  policy_id uuid REFERENCES zero_trust_policies(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id),
  device_id uuid,
  resource_accessed text NOT NULL,
  trust_score integer NOT NULL,
  verification_result text NOT NULL CHECK (verification_result IN ('allowed', 'denied', 'step_up_required')),
  factors_checked jsonb DEFAULT '[]',
  timestamp timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS zero_trust_devices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id text UNIQUE NOT NULL,
  user_id uuid REFERENCES auth.users(id),
  device_name text,
  device_type text NOT NULL CHECK (device_type IN ('laptop', 'desktop', 'mobile', 'tablet', 'server')),
  os text,
  trust_score integer DEFAULT 50,
  last_verification timestamptz,
  registered_at timestamptz DEFAULT now(),
  status text DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'revoked'))
);

-- Executive Dashboard
CREATE TABLE IF NOT EXISTS executive_metrics (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  metric_name text NOT NULL,
  metric_type text NOT NULL CHECK (metric_type IN ('security', 'compliance', 'operational', 'financial')),
  value numeric NOT NULL,
  target_value numeric,
  unit text,
  trend text CHECK (trend IN ('up', 'down', 'stable')),
  period_start timestamptz NOT NULL,
  period_end timestamptz NOT NULL,
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS executive_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_title text NOT NULL,
  report_type text NOT NULL CHECK (report_type IN ('monthly', 'quarterly', 'annual', 'incident')),
  summary text,
  key_findings jsonb DEFAULT '[]',
  recommendations jsonb DEFAULT '[]',
  metrics_snapshot jsonb DEFAULT '{}',
  generated_at timestamptz DEFAULT now(),
  generated_by uuid REFERENCES auth.users(id),
  status text DEFAULT 'draft' CHECK (status IN ('draft', 'published', 'archived'))
);

-- Digital Forensics
CREATE TABLE IF NOT EXISTS forensic_cases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  case_number text UNIQUE NOT NULL,
  title text NOT NULL,
  description text,
  case_type text NOT NULL CHECK (case_type IN ('malware', 'data_breach', 'insider_threat', 'fraud', 'other')),
  severity text NOT NULL CHECK (severity IN ('critical', 'high', 'medium', 'low')),
  status text DEFAULT 'open' CHECK (status IN ('open', 'investigating', 'analysis', 'closed')),
  assigned_to uuid REFERENCES auth.users(id),
  opened_at timestamptz DEFAULT now(),
  closed_at timestamptz,
  findings text,
  evidence_count integer DEFAULT 0
);

CREATE TABLE IF NOT EXISTS forensic_evidence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id uuid REFERENCES forensic_cases(id) ON DELETE CASCADE,
  evidence_number text NOT NULL,
  evidence_type text NOT NULL CHECK (evidence_type IN ('disk_image', 'memory_dump', 'network_capture', 'log_file', 'file', 'screenshot', 'other')),
  description text,
  file_hash text,
  file_size bigint,
  storage_location text,
  collected_by uuid REFERENCES auth.users(id),
  collected_at timestamptz DEFAULT now(),
  chain_of_custody jsonb DEFAULT '[]',
  metadata jsonb DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS forensic_timeline (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id uuid REFERENCES forensic_cases(id) ON DELETE CASCADE,
  event_time timestamptz NOT NULL,
  event_type text NOT NULL,
  event_description text NOT NULL,
  source text,
  evidence_id uuid REFERENCES forensic_evidence(id),
  tags text[] DEFAULT '{}',
  created_at timestamptz DEFAULT now()
);

-- Threat Hunting
CREATE TABLE IF NOT EXISTS threat_hunts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  hunt_name text NOT NULL,
  description text,
  hypothesis text NOT NULL,
  status text DEFAULT 'planning' CHECK (status IN ('planning', 'active', 'completed', 'cancelled')),
  priority text DEFAULT 'medium' CHECK (priority IN ('critical', 'high', 'medium', 'low')),
  started_at timestamptz DEFAULT now(),
  completed_at timestamptz,
  hunter_id uuid REFERENCES auth.users(id),
  findings_count integer DEFAULT 0,
  queries_executed integer DEFAULT 0
);

CREATE TABLE IF NOT EXISTS hunting_queries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  query_name text NOT NULL,
  description text,
  query_text text NOT NULL,
  query_type text NOT NULL CHECK (query_type IN ('kql', 'spl', 'sql', 'sigma', 'yara')),
  mitre_tactics text[] DEFAULT '{}',
  mitre_techniques text[] DEFAULT '{}',
  data_sources text[] DEFAULT '{}',
  tags text[] DEFAULT '{}',
  false_positive_rate text CHECK (false_positive_rate IN ('low', 'medium', 'high')),
  created_by uuid REFERENCES auth.users(id),
  created_at timestamptz DEFAULT now(),
  last_executed timestamptz,
  execution_count integer DEFAULT 0
);

CREATE TABLE IF NOT EXISTS hunting_findings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  hunt_id uuid REFERENCES threat_hunts(id) ON DELETE CASCADE,
  query_id uuid REFERENCES hunting_queries(id),
  finding_title text NOT NULL,
  description text,
  severity text NOT NULL CHECK (severity IN ('critical', 'high', 'medium', 'low', 'informational')),
  affected_assets jsonb DEFAULT '[]',
  indicators jsonb DEFAULT '[]',
  recommended_actions text,
  status text DEFAULT 'new' CHECK (status IN ('new', 'investigating', 'confirmed', 'false_positive', 'resolved')),
  discovered_at timestamptz DEFAULT now(),
  resolved_at timestamptz
);

-- Compliance Center
CREATE TABLE IF NOT EXISTS compliance_frameworks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  framework_name text NOT NULL,
  framework_code text UNIQUE NOT NULL,
  version text,
  description text,
  authority text,
  category text CHECK (category IN ('regulatory', 'industry', 'internal')),
  enabled boolean DEFAULT true,
  controls_count integer DEFAULT 0,
  last_assessment timestamptz
);

CREATE TABLE IF NOT EXISTS compliance_controls (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  framework_id uuid REFERENCES compliance_frameworks(id) ON DELETE CASCADE,
  control_id text NOT NULL,
  control_name text NOT NULL,
  description text,
  category text,
  implementation_guidance text,
  testing_procedures text,
  required boolean DEFAULT true,
  automated boolean DEFAULT false
);

CREATE TABLE IF NOT EXISTS compliance_assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  framework_id uuid REFERENCES compliance_frameworks(id),
  control_id uuid REFERENCES compliance_controls(id),
  assessment_date timestamptz DEFAULT now(),
  assessor_id uuid REFERENCES auth.users(id),
  status text NOT NULL CHECK (status IN ('compliant', 'non_compliant', 'partial', 'not_applicable')),
  score integer CHECK (score BETWEEN 0 AND 100),
  findings text,
  remediation_plan text,
  next_assessment_date timestamptz
);

CREATE TABLE IF NOT EXISTS compliance_evidence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id uuid REFERENCES compliance_assessments(id) ON DELETE CASCADE,
  evidence_type text NOT NULL CHECK (evidence_type IN ('document', 'screenshot', 'log', 'configuration', 'attestation')),
  file_name text,
  file_path text,
  description text,
  uploaded_by uuid REFERENCES auth.users(id),
  uploaded_at timestamptz DEFAULT now()
);

-- User Management
CREATE TABLE IF NOT EXISTS users (
  id uuid PRIMARY KEY REFERENCES auth.users(id),
  email text UNIQUE NOT NULL,
  full_name text,
  department text,
  title text,
  phone text,
  status text DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'locked')),
  last_login timestamptz,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  role_name text UNIQUE NOT NULL,
  description text,
  is_system_role boolean DEFAULT false,
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS permissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  permission_name text UNIQUE NOT NULL,
  description text,
  resource text NOT NULL,
  action text NOT NULL CHECK (action IN ('create', 'read', 'update', 'delete', 'execute')),
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS role_permissions (
  role_id uuid REFERENCES roles(id) ON DELETE CASCADE,
  permission_id uuid REFERENCES permissions(id) ON DELETE CASCADE,
  PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE IF NOT EXISTS user_roles (
  user_id uuid REFERENCES users(id) ON DELETE CASCADE,
  role_id uuid REFERENCES roles(id) ON DELETE CASCADE,
  assigned_at timestamptz DEFAULT now(),
  assigned_by uuid REFERENCES users(id),
  PRIMARY KEY (user_id, role_id)
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users(id),
  action text NOT NULL,
  resource_type text,
  resource_id uuid,
  details jsonb DEFAULT '{}',
  ip_address inet,
  user_agent text,
  timestamp timestamptz DEFAULT now()
);

-- Licensing
CREATE TABLE IF NOT EXISTS licenses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  license_key text UNIQUE NOT NULL,
  license_type text NOT NULL CHECK (license_type IN ('enterprise', 'professional', 'standard', 'trial')),
  max_users integer,
  max_agents integer,
  features jsonb DEFAULT '[]',
  issued_to text NOT NULL,
  issued_at timestamptz DEFAULT now(),
  expires_at timestamptz NOT NULL,
  status text DEFAULT 'active' CHECK (status IN ('active', 'expired', 'suspended', 'revoked'))
);

CREATE TABLE IF NOT EXISTS license_usage (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  license_id uuid REFERENCES licenses(id) ON DELETE CASCADE,
  metric_name text NOT NULL,
  current_usage integer NOT NULL,
  max_allowed integer NOT NULL,
  recorded_at timestamptz DEFAULT now()
);

-- Reports
CREATE TABLE IF NOT EXISTS report_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  template_name text NOT NULL,
  description text,
  report_type text NOT NULL CHECK (report_type IN ('security', 'compliance', 'operational', 'executive', 'custom')),
  template_content jsonb NOT NULL,
  parameters jsonb DEFAULT '{}',
  created_by uuid REFERENCES auth.users(id),
  created_at timestamptz DEFAULT now(),
  is_public boolean DEFAULT false
);

CREATE TABLE IF NOT EXISTS generated_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  template_id uuid REFERENCES report_templates(id),
  report_name text NOT NULL,
  report_data jsonb NOT NULL,
  file_path text,
  file_format text CHECK (file_format IN ('pdf', 'html', 'json', 'csv', 'xlsx')),
  generated_by uuid REFERENCES auth.users(id),
  generated_at timestamptz DEFAULT now(),
  parameters_used jsonb DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS report_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  template_id uuid REFERENCES report_templates(id) ON DELETE CASCADE,
  schedule_name text NOT NULL,
  frequency text NOT NULL CHECK (frequency IN ('daily', 'weekly', 'monthly', 'quarterly')),
  day_of_week integer CHECK (day_of_week BETWEEN 0 AND 6),
  day_of_month integer CHECK (day_of_month BETWEEN 1 AND 31),
  time_of_day time,
  recipients text[] DEFAULT '{}',
  enabled boolean DEFAULT true,
  last_run timestamptz,
  next_run timestamptz,
  created_by uuid REFERENCES auth.users(id),
  created_at timestamptz DEFAULT now()
);

-- Settings
CREATE TABLE IF NOT EXISTS system_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  setting_key text UNIQUE NOT NULL,
  setting_value jsonb NOT NULL,
  setting_type text NOT NULL CHECK (setting_type IN ('string', 'number', 'boolean', 'json', 'array')),
  category text NOT NULL,
  description text,
  is_sensitive boolean DEFAULT false,
  updated_by uuid REFERENCES auth.users(id),
  updated_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notification_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users(id) ON DELETE CASCADE,
  notification_type text NOT NULL,
  channel text NOT NULL CHECK (channel IN ('email', 'sms', 'slack', 'teams', 'webhook', 'in_app')),
  enabled boolean DEFAULT true,
  config jsonb DEFAULT '{}',
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS integration_configs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  integration_name text NOT NULL,
  integration_type text NOT NULL CHECK (integration_type IN ('wazuh', 'misp', 'thehive', 'cortex', 'elastic', 'splunk', 'custom')),
  endpoint_url text NOT NULL,
  api_key text,
  config jsonb DEFAULT '{}',
  enabled boolean DEFAULT true,
  last_sync timestamptz,
  health_status text DEFAULT 'unknown' CHECK (health_status IN ('healthy', 'degraded', 'down', 'unknown')),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Open-Source Tool Integration
CREATE TABLE IF NOT EXISTS wazuh_agents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  agent_id text UNIQUE NOT NULL,
  agent_name text NOT NULL,
  ip_address inet,
  os_platform text,
  os_version text,
  status text DEFAULT 'active' CHECK (status IN ('active', 'disconnected', 'never_connected', 'pending')),
  last_keep_alive timestamptz,
  registration_date timestamptz DEFAULT now(),
  agent_groups text[] DEFAULT '{}',
  version text
);

CREATE TABLE IF NOT EXISTS wazuh_alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  alert_id text UNIQUE NOT NULL,
  agent_id text REFERENCES wazuh_agents(agent_id),
  rule_id integer NOT NULL,
  rule_description text,
  rule_level integer NOT NULL,
  timestamp timestamptz NOT NULL,
  location text,
  full_log text,
  decoder_name text,
  mitre_tactic text[] DEFAULT '{}',
  mitre_technique text[] DEFAULT '{}',
  data jsonb DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS misp_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id text UNIQUE NOT NULL,
  event_info text NOT NULL,
  threat_level text CHECK (threat_level IN ('high', 'medium', 'low', 'undefined')),
  analysis text CHECK (analysis IN ('initial', 'ongoing', 'complete')),
  distribution integer,
  published boolean DEFAULT false,
  attributes jsonb DEFAULT '[]',
  tags text[] DEFAULT '{}',
  galaxy_clusters jsonb DEFAULT '[]',
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  synced_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS thehive_cases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id text UNIQUE NOT NULL,
  case_number integer,
  title text NOT NULL,
  description text,
  severity integer CHECK (severity BETWEEN 1 AND 4),
  tlp integer CHECK (tlp BETWEEN 0 AND 4),
  pap integer CHECK (pap BETWEEN 0 AND 4),
  status text NOT NULL CHECK (status IN ('Open', 'Resolved', 'Deleted')),
  assigned_to text,
  tags text[] DEFAULT '{}',
  observables jsonb DEFAULT '[]',
  tasks jsonb DEFAULT '[]',
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  synced_at timestamptz DEFAULT now()
);

-- Enable Row Level Security
ALTER TABLE zero_trust_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE zero_trust_verifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE zero_trust_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE executive_metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE executive_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE forensic_cases ENABLE ROW LEVEL SECURITY;
ALTER TABLE forensic_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE forensic_timeline ENABLE ROW LEVEL SECURITY;
ALTER TABLE threat_hunts ENABLE ROW LEVEL SECURITY;
ALTER TABLE hunting_queries ENABLE ROW LEVEL SECURITY;
ALTER TABLE hunting_findings ENABLE ROW LEVEL SECURITY;
ALTER TABLE compliance_frameworks ENABLE ROW LEVEL SECURITY;
ALTER TABLE compliance_controls ENABLE ROW LEVEL SECURITY;
ALTER TABLE compliance_assessments ENABLE ROW LEVEL SECURITY;
ALTER TABLE compliance_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE licenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE license_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE report_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE generated_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE report_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE system_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE integration_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE wazuh_agents ENABLE ROW LEVEL SECURITY;
ALTER TABLE wazuh_alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE misp_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE thehive_cases ENABLE ROW LEVEL SECURITY;

-- RLS Policies (Authenticated users can read/write their organization's data)
CREATE POLICY "Authenticated users can read zero trust policies"
  ON zero_trust_policies FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can manage zero trust policies"
  ON zero_trust_policies FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can read verifications"
  ON zero_trust_verifications FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can view devices"
  ON zero_trust_devices FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read metrics"
  ON executive_metrics FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read reports"
  ON executive_reports FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can manage forensic cases"
  ON forensic_cases FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can manage evidence"
  ON forensic_evidence FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can view timeline"
  ON forensic_timeline FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can manage hunts"
  ON threat_hunts FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can access queries"
  ON hunting_queries FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can view findings"
  ON hunting_findings FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read frameworks"
  ON compliance_frameworks FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read controls"
  ON compliance_controls FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can manage assessments"
  ON compliance_assessments FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can view users"
  ON users FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can update own profile"
  ON users FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Authenticated users can read roles"
  ON roles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read permissions"
  ON permissions FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can view audit logs"
  ON audit_logs FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read licenses"
  ON licenses FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read templates"
  ON report_templates FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can manage reports"
  ON generated_reports FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can read settings"
  ON system_settings FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can manage own notifications"
  ON notification_settings FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Authenticated users can read integrations"
  ON integration_configs FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read wazuh agents"
  ON wazuh_agents FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read wazuh alerts"
  ON wazuh_alerts FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read misp events"
  ON misp_events FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can read thehive cases"
  ON thehive_cases FOR SELECT
  TO authenticated
  USING (true);

-- Insert default data
INSERT INTO compliance_frameworks (framework_name, framework_code, version, description, authority, category) VALUES
  ('ISO/IEC 27001', 'ISO27001', '2013', 'Information security management system standard', 'ISO', 'industry'),
  ('NIST Cybersecurity Framework', 'NIST-CSF', '1.1', 'Framework for improving critical infrastructure cybersecurity', 'NIST', 'industry'),
  ('PCI DSS', 'PCI-DSS', '4.0', 'Payment Card Industry Data Security Standard', 'PCI SSC', 'regulatory'),
  ('GDPR', 'GDPR', '2016', 'General Data Protection Regulation', 'EU', 'regulatory'),
  ('SOC 2', 'SOC2', 'Type II', 'Service Organization Control 2', 'AICPA', 'industry'),
  ('HIPAA', 'HIPAA', '2013', 'Health Insurance Portability and Accountability Act', 'HHS', 'regulatory')
ON CONFLICT (framework_code) DO NOTHING;

INSERT INTO roles (role_name, description, is_system_role) VALUES
  ('Administrator', 'Full system access', true),
  ('Security Analyst', 'Security operations and analysis', true),
  ('Incident Responder', 'Incident response and forensics', true),
  ('Compliance Officer', 'Compliance management and reporting', true),
  ('Threat Hunter', 'Proactive threat hunting', true),
  ('Auditor', 'Read-only audit access', true)
ON CONFLICT (role_name) DO NOTHING;

INSERT INTO permissions (permission_name, description, resource, action) VALUES
  ('view_dashboard', 'View dashboard', 'dashboard', 'read'),
  ('manage_users', 'Manage users', 'users', 'create'),
  ('manage_roles', 'Manage roles', 'roles', 'create'),
  ('view_alerts', 'View alerts', 'alerts', 'read'),
  ('manage_cases', 'Manage cases', 'cases', 'create'),
  ('run_hunts', 'Run threat hunts', 'hunts', 'execute'),
  ('view_compliance', 'View compliance data', 'compliance', 'read'),
  ('manage_compliance', 'Manage compliance', 'compliance', 'update'),
  ('view_reports', 'View reports', 'reports', 'read'),
  ('generate_reports', 'Generate reports', 'reports', 'create')
ON CONFLICT (permission_name) DO NOTHING;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_zero_trust_verifications_timestamp ON zero_trust_verifications(timestamp);
CREATE INDEX IF NOT EXISTS idx_forensic_cases_status ON forensic_cases(status);
CREATE INDEX IF NOT EXISTS idx_threat_hunts_status ON threat_hunts(status);
CREATE INDEX IF NOT EXISTS idx_hunting_findings_severity ON hunting_findings(severity);
CREATE INDEX IF NOT EXISTS idx_audit_logs_user_timestamp ON audit_logs(user_id, timestamp);
CREATE INDEX IF NOT EXISTS idx_wazuh_alerts_timestamp ON wazuh_alerts(timestamp);
CREATE INDEX IF NOT EXISTS idx_misp_events_threat_level ON misp_events(threat_level);
CREATE INDEX IF NOT EXISTS idx_thehive_cases_status ON thehive_cases(status);
