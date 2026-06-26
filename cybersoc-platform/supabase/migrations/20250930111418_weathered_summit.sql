-- Initial database schema for CyberSOC

-- Users and Authentication
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(255) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(50) DEFAULT 'analyst',
    first_name VARCHAR(255),
    last_name VARCHAR(255),
    is_active BOOLEAN DEFAULT true,
    last_login TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Assets
CREATE TABLE assets (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL, -- server, workstation, network, database, application, cloud, container
    ip VARCHAR(45),
    status VARCHAR(50) DEFAULT 'online', -- online, offline, compromised, maintenance
    risk_score INTEGER DEFAULT 0,
    last_seen TIMESTAMP,
    os VARCHAR(255),
    location VARCHAR(255),
    owner VARCHAR(255),
    criticality VARCHAR(50) DEFAULT 'medium', -- critical, high, medium, low
    vulnerabilities INTEGER DEFAULT 0,
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Threat Events
CREATE TABLE threat_events (
    id SERIAL PRIMARY KEY,
    external_id VARCHAR(255),
    integration_id INTEGER,
    asset_id INTEGER REFERENCES assets(id),
    timestamp TIMESTAMP NOT NULL,
    severity VARCHAR(50) NOT NULL, -- critical, high, medium, low
    type VARCHAR(255) NOT NULL,
    source VARCHAR(255),
    destination VARCHAR(255),
    description TEXT,
    status VARCHAR(50) DEFAULT 'active', -- active, investigating, resolved
    indicators JSONB,
    raw_data JSONB,
    assigned_to INTEGER REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Honeypots
CREATE TABLE honeypots (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL, -- web, ssh, database, file, email, iot, scada
    status VARCHAR(50) DEFAULT 'active', -- active, triggered, inactive
    interactions INTEGER DEFAULT 0,
    last_activity TIMESTAMP,
    location_x FLOAT,
    location_y FLOAT,
    location_z FLOAT,
    attackers JSONB,
    techniques JSONB,
    config JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Forensic Cases
CREATE TABLE forensic_cases (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    investigator_id INTEGER REFERENCES users(id),
    status VARCHAR(50) DEFAULT 'open', -- open, investigating, closed
    priority VARCHAR(50) DEFAULT 'medium', -- critical, high, medium, low
    artifacts INTEGER DEFAULT 0,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Forensic Timeline Events
CREATE TABLE forensic_events (
    id SERIAL PRIMARY KEY,
    case_id INTEGER REFERENCES forensic_cases(id),
    timestamp TIMESTAMP NOT NULL,
    type VARCHAR(255) NOT NULL,
    description TEXT,
    evidence VARCHAR(255),
    hash VARCHAR(255),
    source VARCHAR(255),
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Evidence Items
CREATE TABLE evidence_items (
    id SERIAL PRIMARY KEY,
    case_id INTEGER REFERENCES forensic_cases(id),
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL, -- disk, memory, network, log, registry, file
    size_bytes BIGINT,
    hash VARCHAR(255),
    collected_at TIMESTAMP,
    chain_of_custody JSONB,
    file_path VARCHAR(500),
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Threat Intelligence
CREATE TABLE threat_intelligence (
    id SERIAL PRIMARY KEY,
    external_id VARCHAR(255),
    integration_id INTEGER,
    ioc VARCHAR(500) NOT NULL UNIQUE,
    type VARCHAR(50) NOT NULL, -- ip, domain, hash, url, email
    confidence INTEGER DEFAULT 50,
    severity VARCHAR(50) DEFAULT 'medium',
    source VARCHAR(255),
    first_seen TIMESTAMP,
    last_seen TIMESTAMP,
    tags JSONB,
    campaign VARCHAR(255),
    attribution VARCHAR(255),
    raw_data JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Playbooks
CREATE TABLE playbooks (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    trigger_type VARCHAR(50), -- event, alert, manual
    trigger_conditions JSONB,
    steps JSONB,
    status VARCHAR(50) DEFAULT 'active', -- active, inactive, draft
    created_by INTEGER REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Playbook Executions
CREATE TABLE playbook_executions (
    id SERIAL PRIMARY KEY,
    playbook_id INTEGER REFERENCES playbooks(id),
    trigger_event_id INTEGER REFERENCES threat_events(id),
    trigger_alert_id INTEGER,
    status VARCHAR(50) DEFAULT 'running', -- running, completed, failed, paused
    progress INTEGER DEFAULT 0,
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    error_message TEXT,
    results JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Cloud Resources
CREATE TABLE cloud_resources (
    id SERIAL PRIMARY KEY,
    external_id VARCHAR(255),
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL, -- ec2, rds, s3, lambda, ecs, eks, storage, network
    provider VARCHAR(50) NOT NULL, -- aws, azure, gcp, sangfor
    region VARCHAR(100),
    status VARCHAR(50) DEFAULT 'running', -- running, stopped, terminated, error
    security_score INTEGER DEFAULT 0,
    compliance JSONB,
    tags JSONB,
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Integrations
CREATE TABLE integrations (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL, -- edr, ndr, siem, firewall, waf, cloud, hci
    vendor VARCHAR(100),
    status VARCHAR(50) DEFAULT 'inactive', -- connected, disconnected, error, inactive
    config JSONB,
    last_sync TIMESTAMP,
    events_received INTEGER DEFAULT 0,
    health_score INTEGER DEFAULT 0,
    poll_interval INTEGER DEFAULT 60000, -- milliseconds
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Threat Hunts
CREATE TABLE threat_hunts (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    query TEXT NOT NULL,
    status VARCHAR(50) DEFAULT 'scheduled', -- running, completed, scheduled, failed
    results INTEGER DEFAULT 0,
    false_positives INTEGER DEFAULT 0,
    created_by INTEGER REFERENCES users(id),
    hypothesis TEXT,
    tactics JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Detection Rules
CREATE TABLE detection_rules (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    rule_type VARCHAR(50), -- signature, anomaly, correlation
    conditions JSONB,
    actions JSONB,
    severity VARCHAR(50) DEFAULT 'medium',
    status VARCHAR(50) DEFAULT 'active',
    created_by INTEGER REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Correlated Alerts
CREATE TABLE correlated_alerts (
    id SERIAL PRIMARY KEY,
    type VARCHAR(255) NOT NULL,
    severity VARCHAR(50) NOT NULL,
    source VARCHAR(255),
    description TEXT,
    events JSONB, -- Array of event IDs
    confidence FLOAT,
    status VARCHAR(50) DEFAULT 'active',
    assigned_to INTEGER REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Audit Log
CREATE TABLE audit_log (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    action VARCHAR(255) NOT NULL,
    resource_type VARCHAR(100),
    resource_id INTEGER,
    details JSONB,
    ip_address VARCHAR(45),
    user_agent TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for performance
CREATE INDEX idx_threat_events_timestamp ON threat_events(timestamp);
CREATE INDEX idx_threat_events_severity ON threat_events(severity);
CREATE INDEX idx_threat_events_status ON threat_events(status);
CREATE INDEX idx_threat_events_source ON threat_events(source);
CREATE INDEX idx_assets_type ON assets(type);
CREATE INDEX idx_assets_status ON assets(status);
CREATE INDEX idx_threat_intelligence_ioc ON threat_intelligence(ioc);
CREATE INDEX idx_threat_intelligence_type ON threat_intelligence(type);
CREATE INDEX idx_integrations_status ON integrations(status);
CREATE INDEX idx_audit_log_user_id ON audit_log(user_id);
CREATE INDEX idx_audit_log_created_at ON audit_log(created_at);