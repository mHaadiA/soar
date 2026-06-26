# CyberSOC Platform - Deployment Guide

> **Implementation status — please read.** This guide mixes the current and an earlier
> (Supabase-based) architecture. The shipping default is a **self-hosted PostgreSQL**
> database managed by Knex migrations (`cd backend && npm run migrate`), **not** Supabase
> auto-applied migrations — see `FRESH_VM_DEPLOYMENT.md` for the supported path. Sections
> describing Supabase PITR backups, `supabase_migrations.schema_migrations`, and a
> TypeScript backend build do not match the codebase. Integration "Add/Test connection"
> flows exercise a generic HTTP poller, not validated per-vendor connectors, so
> "integration health checks passing" reflects reachability, not vendor-certified sync.
> Use `FRESH_VM_DEPLOYMENT.md` + `QUICK_START.md` as authoritative until this guide is
> reconciled. See `PROJECT_STATUS.md`.

## Table of Contents
1. [System Requirements](#system-requirements)
2. [Prerequisites](#prerequisites)
3. [Installation Steps](#installation-steps)
4. [Configuration](#configuration)
5. [Database Setup](#database-setup)
6. [Integration Setup](#integration-setup)
7. [Security Hardening](#security-hardening)
8. [Monitoring & Logging](#monitoring--logging)
9. [Backup & Recovery](#backup--recovery)
10. [Troubleshooting](#troubleshooting)

---

## System Requirements

### Minimum Requirements
- **CPU**: 4 cores
- **RAM**: 16 GB
- **Storage**: 500 GB SSD
- **Network**: 1 Gbps
- **OS**: Ubuntu 22.04 LTS, CentOS 8+, or RHEL 8+

### Recommended Requirements
- **CPU**: 8+ cores
- **RAM**: 32+ GB
- **Storage**: 1+ TB NVMe SSD
- **Network**: 10 Gbps
- **OS**: Ubuntu 22.04 LTS (recommended)

### Supported Browsers
- Chrome 90+
- Firefox 88+
- Edge 90+
- Safari 14+

---

## Prerequisites

### Required Software
```bash
# Node.js 18+ LTS
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs

# Docker & Docker Compose
curl -fsSL https://get.docker.com | sh
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# PostgreSQL Client (for Supabase)
sudo apt-get install -y postgresql-client

# Git
sudo apt-get install -y git
```

### Network Requirements
- Open ports: 80 (HTTP), 443 (HTTPS), 3001 (API), 5173 (Dev)
- Access to Supabase API (api.supabase.co)
- Optional: Access to threat intelligence feeds

---

## Installation Steps

### 1. Clone Repository
```bash
git clone https://github.com/your-org/cybersoc-platform.git
cd cybersoc-platform
```

### 2. Frontend Setup
```bash
# Install dependencies
npm install

# Configure environment
cp .env.example .env
nano .env
```

Update `.env` with your configuration:
```env
# Supabase Configuration
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key

# API Configuration
VITE_API_URL=http://localhost:3001
```

### 3. Backend Setup
```bash
cd backend

# Install dependencies
npm install

# Configure environment
cp .env.example .env
nano .env
```

Update `backend/.env`:
```env
# Server Configuration
NODE_ENV=production
PORT=3001
FRONTEND_URL=https://your-domain.com

# Database (Supabase)
DATABASE_URL=postgresql://postgres:[YOUR-PASSWORD]@db.your-project.supabase.co:5432/postgres
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
SUPABASE_SERVICE_KEY=your-service-key

# Security
JWT_SECRET=generate-a-secure-random-string-here
SESSION_SECRET=another-secure-random-string

# Redis (optional - for caching)
REDIS_URL=redis://localhost:6379

# Elasticsearch (optional - for log analysis)
ELASTICSEARCH_URL=http://localhost:9200
```

### 4. Build Application
```bash
# Build frontend
cd ..
npm run build

# Build backend (if TypeScript)
cd backend
npm run build
```

---

## Configuration

### Database Setup

The platform uses Supabase PostgreSQL. Migrations are automatically applied.

#### Verify Database
```bash
# Check tables
psql $DATABASE_URL -c "\dt"

# Verify migrations
psql $DATABASE_URL -c "SELECT * FROM supabase_migrations.schema_migrations;"
```

#### Initial Data
```sql
-- Insert sample compliance frameworks (already done in migration)
-- Insert default users via Supabase Dashboard or API

-- Create first admin user
INSERT INTO users (id, email, full_name, department, title, status)
VALUES (
  'auth-user-id-from-supabase',
  'admin@example.com',
  'System Administrator',
  'Security',
  'CISO',
  'active'
);
```

---

## Integration Setup

### 1. Wazuh SIEM Integration

#### Install Wazuh Manager
```bash
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" | tee -a /etc/apt/sources.list.d/wazuh.list
apt-get update
apt-get install wazuh-manager
```

#### Configure API Access
```bash
# Enable Wazuh API
systemctl enable wazuh-manager
systemctl start wazuh-manager

# Get API credentials
curl -u wazuh:wazuh -k -X GET "https://localhost:55000/security/user/authenticate"
```

#### Add to CyberSOC
1. Navigate to **Integrations** module
2. Click **Add Integration**
3. Select **Wazuh**
4. Enter API URL: `https://wazuh-server:55000`
5. Enter API credentials
6. Test connection

### 2. MISP Threat Intelligence

#### Install MISP
```bash
# Follow official MISP installation guide
wget -O /tmp/INSTALL.sh https://raw.githubusercontent.com/MISP/MISP/2.4/INSTALL/INSTALL.sh
bash /tmp/INSTALL.sh
```

#### Configure Integration
1. Generate MISP API key in MISP UI
2. In CyberSOC: **Integrations** → **Add Integration** → **MISP**
3. Enter MISP URL and API key
4. Configure sync settings

### 3. TheHive Incident Response

#### Install TheHive
```bash
# Using Docker
docker run -d \
  --name thehive \
  -p 9000:9000 \
  -v thehive-data:/opt/thp/thehive/data \
  strangebee/thehive:5.0
```

#### Configure Integration
1. Create API key in TheHive
2. In CyberSOC: **Integrations** → **Add Integration** → **TheHive**
3. Configure bi-directional sync

---

## Security Hardening

### 1. SSL/TLS Configuration

#### Install Certbot
```bash
sudo apt-get install certbot python3-certbot-nginx
```

#### Generate Certificate
```bash
sudo certbot --nginx -d your-domain.com -d www.your-domain.com
```

#### Nginx Configuration
```nginx
server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;

    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;

    # Frontend
    location / {
        root /var/www/cybersoc/dist;
        try_files $uri $uri/ /index.html;
    }

    # API
    location /api/ {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
    }
}
```

### 2. Firewall Configuration

```bash
# UFW
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable

# Fail2ban
sudo apt-get install fail2ban
sudo systemctl enable fail2ban
```

### 3. Database Security

```sql
-- Enable Row Level Security (already enabled in migrations)
-- Rotate service keys regularly via Supabase Dashboard
-- Enable 2FA for Supabase account
```

---

## Monitoring & Logging

### Application Logs
```bash
# Frontend logs (Vite)
npm run dev > logs/frontend.log 2>&1

# Backend logs
cd backend
npm start > ../logs/backend.log 2>&1
```

### System Monitoring

#### Install Prometheus & Grafana
```bash
docker run -d -p 9090:9090 --name prometheus prom/prometheus
docker run -d -p 3000:3000 --name grafana grafana/grafana
```

#### Configure Metrics Endpoint
```javascript
// backend/src/server.js
const promClient = require('prom-client');
const register = new promClient.Registry();

app.get('/metrics', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});
```

---

## Backup & Recovery

### Database Backup

#### Automated Supabase Backups
Supabase provides automatic daily backups (Point-in-Time Recovery).

#### Manual Backup
```bash
# Backup
pg_dump $DATABASE_URL > backup_$(date +%Y%m%d).sql

# Restore
psql $DATABASE_URL < backup_20250131.sql
```

### Configuration Backup
```bash
# Backup configs
tar -czf config-backup-$(date +%Y%m%d).tar.gz \
  .env \
  backend/.env \
  nginx.conf

# Backup to S3
aws s3 cp config-backup-*.tar.gz s3://your-backup-bucket/
```

---

## Troubleshooting

### Common Issues

#### Port Already in Use
```bash
# Find process
sudo lsof -i :3001

# Kill process
sudo kill -9 <PID>
```

#### Database Connection Failed
```bash
# Test connection
psql $DATABASE_URL -c "SELECT 1"

# Check network
ping db.your-project.supabase.co
```

#### Build Errors
```bash
# Clear caches
rm -rf node_modules package-lock.json
npm cache clean --force
npm install
```

### Logs Location
- Frontend: `./logs/frontend.log`
- Backend: `./logs/backend.log`
- Nginx: `/var/log/nginx/error.log`
- Wazuh: `/var/ossec/logs/ossec.log`

### Support
- Documentation: https://docs.cybersoc.io
- Community: https://community.cybersoc.io
- Email: support@cybersoc.io
- Emergency: +1-555-SECURITY

---

## Post-Deployment Checklist

- [ ] SSL/TLS configured and working
- [ ] Firewall rules applied
- [ ] Database backups scheduled
- [ ] Monitoring dashboards configured
- [ ] Log aggregation working
- [ ] Integration health checks passing
- [ ] Admin user created and tested
- [ ] Password policy enforced
- [ ] 2FA enabled for all users
- [ ] Security scan completed
- [ ] Load testing performed
- [ ] Disaster recovery plan documented
- [ ] Team training completed

---

## Next Steps

1. Review [OPERATIONAL_MANUAL.md](./OPERATIONAL_MANUAL.md) for daily operations
2. Configure alert rules and notifications
3. Set up automated reports
4. Train SOC team on platform features
5. Integrate with existing security tools

For questions or issues, contact the security team or open a support ticket.
