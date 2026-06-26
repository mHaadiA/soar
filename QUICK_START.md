# CyberSOC Platform - Quick Start Guide

> **Implementation status — please read.** Quick Start brings up the UI and backend
> quickly, but note: this build defaults to a **local PostgreSQL** database, not Supabase —
> ignore the `SUPABASE_*` variables here and follow `FRESH_VM_DEPLOYMENT.md`. The bundled
> Wazuh/MISP/TheHive/Cortex/Grafana containers start, but CyberSOC's connections to them go
> through a generic poller, not tested per-tool integrations, so they are not "configured"
> simply by starting. "Configure playbooks" and "test incident response workflows" refer to
> UI-only flows — the **SOAR playbook engine is not implemented**, so automated playbook
> execution will not run. Treat this as a demo/evaluation bring-up, not a production-ready
> SOC. See `PROJECT_STATUS.md`.

## One-Command Deployment

### Prerequisites
- Ubuntu 20.04/22.04, Debian 11/12, CentOS 8+, Rocky Linux 8+, or Windows 10/11
- Minimum 16GB RAM (32GB recommended)
- Minimum 100GB disk space (500GB recommended for production)
- Minimum 4 CPU cores (8 cores recommended)
- Root/Administrator access

### Linux Deployment

1. **Quick Deploy (Recommended)**
   ```bash
   sudo ./deploy.sh
   ```

2. **Docker-Only Deploy**
   ```bash
   docker compose -f docker-compose.production.yml up -d
   ```

### Windows Deployment

1. **PowerShell (Run as Administrator)**
   ```powershell
   .\deploy.ps1
   ```

### Manual Docker Deploy

```bash
# Configure environment
cp .env.example .env
nano .env  # Update with your credentials

# Start services
docker compose -f docker-compose.production.yml up -d

# View logs
docker compose -f docker-compose.production.yml logs -f
```

## Access Services

After deployment, access the following services:

| Service | URL | Default Credentials |
|---------|-----|-------------------|
| **CyberSOC Frontend** | http://localhost | Create on first login |
| **Backend API** | http://localhost:3001 | - |
| **Wazuh Dashboard** | http://localhost:5601 | admin / SecretPassword |
| **MISP** | https://localhost:8443 | admin@cybersoc.local / admin_password |
| **TheHive** | http://localhost:9000 | admin@thehive.local / secret |
| **Cortex** | http://localhost:9001 | admin / admin |
| **Grafana** | http://localhost:3000 | admin / admin |
| **Elasticsearch** | http://localhost:9200 | - |

## Initial Configuration

### 1. Update Environment Variables

Edit the `.env` file with your actual credentials:

```bash
nano /opt/cybersoc/.env
```

Required variables:
```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key-here
SUPABASE_SERVICE_KEY=your-service-key-here
DATABASE_URL=postgresql://postgres:password@db.your-project.supabase.co:5432/postgres
```

### 2. Restart Services

```bash
cd /opt/cybersoc
docker compose -f docker-compose.production.yml restart
```

### 3. Change Default Passwords

**CRITICAL**: Change all default passwords immediately:

- Wazuh Dashboard: Settings → Security → Users
- MISP: Administration → List Users
- TheHive: Admin → Users
- Grafana: Configuration → Users

### 4. Configure Integrations

Access CyberSOC → Integrations and configure:

- **Wazuh**: http://wazuh-manager:55000 (admin / SecretPassword)
- **MISP**: https://misp:443 (API key from MISP → My Profile)
- **TheHive**: http://thehive:9000 (API key from TheHive → Admin → Users)
- **Cortex**: http://cortex:9001 (API key from Cortex → Organization → Users)

## Verification

### Check Service Health

```bash
# All containers status
docker compose -f docker-compose.production.yml ps

# Frontend health
curl http://localhost/health

# Backend health
curl http://localhost:3001/health

# Wazuh manager
curl http://localhost:55000/
```

### View Logs

```bash
# All services
docker compose -f docker-compose.production.yml logs -f

# Specific service
docker compose -f docker-compose.production.yml logs -f frontend
docker compose -f docker-compose.production.yml logs -f backend
docker compose -f docker-compose.production.yml logs -f wazuh-manager
```

## Common Operations

### Stop All Services
```bash
cd /opt/cybersoc
docker compose -f docker-compose.production.yml down
```

### Restart All Services
```bash
cd /opt/cybersoc
docker compose -f docker-compose.production.yml restart
```

### Update Platform
```bash
cd /opt/cybersoc
git pull
docker compose -f docker-compose.production.yml up -d --build
```

### Backup Data
```bash
# Backup volumes
docker compose -f docker-compose.production.yml down
tar -czf cybersoc-backup-$(date +%Y%m%d).tar.gz /var/lib/docker/volumes/

# Restart
docker compose -f docker-compose.production.yml up -d
```

## Firewall Configuration

Ensure the following ports are open:

- **80/tcp**: HTTP (Frontend)
- **443/tcp**: HTTPS (Frontend)
- **3001/tcp**: Backend API
- **5601/tcp**: Wazuh Dashboard
- **8443/tcp**: MISP
- **9000/tcp**: TheHive
- **9001/tcp**: Cortex
- **3000/tcp**: Grafana
- **1514/tcp**: Wazuh agent communication
- **514/udp**: Syslog

## Troubleshooting

### Services Not Starting

```bash
# Check logs
docker compose -f docker-compose.production.yml logs

# Check system resources
free -h
df -h
docker system df
```

### Frontend Not Loading

```bash
# Check nginx config
docker compose -f docker-compose.production.yml exec frontend cat /etc/nginx/nginx.conf

# Rebuild frontend
docker compose -f docker-compose.production.yml up -d --build frontend
```

### Backend Connection Errors

```bash
# Verify environment variables
docker compose -f docker-compose.production.yml exec backend env | grep SUPABASE

# Check database connectivity
docker compose -f docker-compose.production.yml exec backend nc -zv db.your-project.supabase.co 5432
```

### Wazuh Not Connecting

```bash
# Check Wazuh manager status
docker compose -f docker-compose.production.yml exec wazuh-manager /var/ossec/bin/wazuh-control status

# Restart Wazuh
docker compose -f docker-compose.production.yml restart wazuh-manager
```

## Production Recommendations

1. **SSL/TLS**: Configure Let's Encrypt certificates
2. **Firewall**: Restrict access to necessary ports only
3. **Backups**: Schedule daily automated backups
4. **Monitoring**: Set up external health monitoring
5. **Updates**: Apply security updates regularly
6. **Hardening**: Follow CIS benchmarks for Docker
7. **Logging**: Configure centralized log management
8. **Scaling**: Use Docker Swarm or Kubernetes for multi-node

## Documentation

For detailed information, see:

- **Deployment Guide**: [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)
- **Operational Manual**: [OPERATIONAL_MANUAL.md](OPERATIONAL_MANUAL.md)
- **API Documentation**: [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
- **Integration Guide**: [INTEGRATION_GUIDE.md](INTEGRATION_GUIDE.md)

## Support

- Issues: Report on GitHub Issues
- Logs: `/var/log/cybersoc-install.log` (Linux)
- Documentation: See `/opt/cybersoc/` directory

## Next Steps

1. Complete initial configuration
2. Add data sources and integrations
3. Configure alert rules and playbooks
4. Set up user accounts and RBAC
5. Test incident response workflows
6. Review compliance dashboards
7. Configure scheduled reports

---

**Platform Version**: 1.0.0
**Last Updated**: 2025-11-03
