# CyberSOC Production Readiness Checklist

## Platform
- [ ] All containers are running
- [ ] Backend health endpoint returns healthy
- [ ] Frontend UI loads
- [ ] Grafana loads on port 3002
- [ ] API shim routes return HTTP 200
- [ ] /api/threats returns quickly
- [ ] No repeated Knex pool errors in last 10 minutes

## Data Pipeline
- [ ] FortiAnalyzer logs are arriving
- [ ] WAF logs are arriving
- [ ] EDR/syslog source is active
- [ ] Integrations table shows connected sources
- [ ] Log source register is updated
- [ ] Source heartbeat dashboard is working

## Detection
- [ ] Detection rules exist
- [ ] Alerts are being promoted
- [ ] Cron uses locked promote-alerts script
- [ ] MITRE tactic/technique fields are populated
- [ ] Detection Engineering dashboard is working

## Incident Response
- [ ] Incident promotion script works
- [ ] Escalation matrix exists
- [ ] SLA fields are populated
- [ ] Incident Command Center dashboard is working
- [ ] Analyst task queue is populated

## Reporting
- [ ] Daily SOC report generates
- [ ] Shift handover records are created
- [ ] SOC Reporting dashboard is working
- [ ] Reports are stored under reports/daily

## Security
- [ ] .env is chmod 600
- [ ] Certificates are chmod 600 or 640
- [ ] UFW allows only required ports
- [ ] Grafana is restricted to admin network or protected
- [ ] SSH is restricted to admin network
- [ ] Backup directory is restricted

## Retention and Backup
- [ ] Backup script runs successfully
- [ ] Daily backup cron exists
- [ ] Retention script runs successfully
- [ ] Weekly retention cron exists
- [ ] Restore guide exists
- [ ] Latest backup is verified

## Final Sign-off
- [ ] SOC Lead sign-off
- [ ] Network Security sign-off
- [ ] Infrastructure sign-off
- [ ] Management sign-off
