# CyberSOC Enterprise Platform - Operational Manual

## Table of Contents

1. [System Overview](#system-overview)
2. [Daily Operations](#daily-operations)
3. [Module Operations](#module-operations)
4. [Incident Response](#incident-response)
5. [Threat Hunting](#threat-hunting)
6. [Compliance Management](#compliance-management)
7. [User Administration](#user-administration)
8. [Integration Management](#integration-management)
9. [Reporting](#reporting)
10. [Maintenance Procedures](#maintenance-procedures)
11. [Troubleshooting](#troubleshooting)
12. [Best Practices](#best-practices)

---

## System Overview

### Platform Components

The CyberSOC Platform is an enterprise-grade Security Operations Center solution providing:

- **Command Center Dashboard**: Real-time security posture visualization
- **Executive Dashboard**: Strategic KPIs and metrics for leadership
- **Zero Trust Security**: Continuous verification and policy enforcement
- **Threat Intelligence**: Aggregated threat feeds and IOC management
- **Threat Hunting**: Proactive adversary detection
- **Digital Forensics**: Investigation and evidence management
- **Asset Management**: Complete asset inventory and monitoring
- **Honeypot Network**: Deception technology deployment
- **Compliance Center**: Regulatory framework management
- **User Management**: RBAC and access control
- **Reports**: Automated report generation and scheduling
- **Licensing**: License and subscription management
- **Settings**: System configuration and preferences

---

## Daily Operations

### Morning Security Briefing Checklist

1. **Review Command Center Dashboard**
   - Check security health score
   - Review active threats (last 24h)
   - Verify all integrations are healthy
   - Check critical alerts

2. **Executive Dashboard**
   - Review KPIs and metrics
   - Check compliance score
   - Review incident trends
   - Verify license usage

3. **Active Threats**
   - Prioritize critical/high severity threats
   - Assign incidents to analysts
   - Review investigation status
   - Escalate as needed

4. **System Health**
   - Check integration status
   - Verify agent connectivity
   - Review log ingestion rates
   - Check storage capacity

### Throughout the Day

- Monitor real-time alerts
- Respond to incidents per SLA
- Update investigation notes
- Coordinate with team members
- Document findings

### End of Day Tasks

- Update ticket statuses
- Complete shift handover notes
- Review unresolved incidents
- Schedule next-day priorities

---

## Module Operations

### Command Center Dashboard

**Purpose**: Primary operational dashboard for SOC analysts

**Key Features**:
- Real-time threat feed
- Active incident list
- Asset status overview
- Integration health monitoring

**Daily Tasks**:
1. Review threat severity distribution
2. Monitor recent events timeline
3. Check asset vulnerability scores
4. Verify integration connectivity

**Alert Response**:
```
1. Acknowledge alert
2. Assess severity
3. Assign to analyst
4. Begin investigation
5. Document findings
6. Escalate if needed
```

---

### Executive Dashboard

**Purpose**: Strategic overview for security leadership

**Key Metrics**:
- Overall security posture score
- Compliance rate
- Active incidents count
- Mean time to detect/respond
- Security investment ROI

**Monthly Review**:
1. Generate executive summary
2. Review trend analysis
3. Identify improvement areas
4. Update leadership

---

### Zero Trust Module

**Purpose**: Continuous verification and access control

**Policy Management**:
1. Navigate to **Zero Trust** module
2. Click **New Policy**
3. Define policy type (device/user/network/application/data)
4. Set trust score threshold
5. Configure conditions and actions
6. Enable policy

**Device Registration**:
1. User registers device
2. System assigns initial trust score
3. Continuous verification begins
4. Score adjusts based on behavior

**Trust Score Factors**:
- Device compliance
- Encryption status
- Patch level
- Authentication methods
- Location/network
- Behavioral patterns

**Best Practices**:
- Review policies monthly
- Adjust thresholds based on risk
- Monitor suspended devices
- Investigate low trust scores

---

### Threat Intelligence

**Purpose**: Centralized IOC management and threat tracking

**IOC Management**:
1. Navigate to **Threat Intel** module
2. Review active indicators
3. Add new IOCs from feeds
4. Tag and categorize
5. Set expiration dates

**Feed Integration**:
- MISP events (automatic sync)
- Commercial feeds
- OSINT sources
- Internal threat data

**Daily Tasks**:
1. Review new IOCs
2. Cross-reference with logs
3. Update confidence scores
4. Archive stale indicators

---

### Threat Hunting

**Purpose**: Proactive adversary detection

**Starting a Hunt**:
1. Navigate to **Threat Hunting** module
2. Click **New Hunt**
3. Define hypothesis
4. Select hunting queries
5. Set priority level
6. Execute hunt

**Query Library**:
- Pre-built detection queries
- MITRE ATT&CK mapped
- Custom query creation
- Community queries

**Hunt Workflow**:
```
1. Define hypothesis
2. Select data sources
3. Execute queries
4. Analyze results
5. Document findings
6. Create detections
7. Update TTPs
```

**Example Hunts**:
- Lateral movement detection
- Credential dumping
- Persistence mechanisms
- C2 communications
- Data exfiltration

---

### Digital Forensics

**Purpose**: Investigation and evidence management

**Case Management**:
1. Navigate to **Digital Forensics** module
2. Click **New Case**
3. Enter case details
4. Assign investigator
5. Add evidence items
6. Build timeline

**Evidence Chain of Custody**:
1. Collect evidence
2. Hash and document
3. Store securely
4. Log all access
5. Maintain chain integrity

**Investigation Process**:
```
1. Case opened
2. Evidence collected
3. Analysis performed
4. Timeline reconstructed
5. Findings documented
6. Report generated
7. Case closed
```

**Evidence Types**:
- Disk images
- Memory dumps
- Network captures
- Log files
- Screenshots
- Documents

---

### Asset Management

**Purpose**: Complete asset inventory and monitoring

**Asset Discovery**:
- Automatic network scanning
- Agent-based reporting
- Cloud resource discovery
- Integration imports

**Asset Lifecycle**:
1. Discovery
2. Classification
3. Vulnerability assessment
4. Monitoring
5. Decommissioning

**Risk Assessment**:
- Criticality rating
- Vulnerability count
- Exposure level
- Compliance status

---

### Compliance Center

**Purpose**: Regulatory framework management

**Supported Frameworks**:
- ISO/IEC 27001
- NIST Cybersecurity Framework
- PCI DSS
- GDPR
- SOC 2
- HIPAA

**Assessment Workflow**:
1. Select framework
2. Review controls
3. Conduct assessment
4. Upload evidence
5. Document findings
6. Generate report

**Continuous Compliance**:
- Automated control testing
- Evidence collection
- Gap analysis
- Remediation tracking

---

### User Management

**Purpose**: User and role-based access control

**Adding Users**:
1. Navigate to **User Management**
2. Click **Add User**
3. Enter user details
4. Assign roles
5. Set permissions
6. Send invitation

**Role Management**:
- Administrator: Full access
- Security Analyst: Operational access
- Incident Responder: IR and forensics
- Compliance Officer: Compliance management
- Threat Hunter: Hunting operations
- Auditor: Read-only access

**Access Review**:
- Quarterly access review
- Disable inactive users
- Update role assignments
- Audit permission changes

---

### Reports Module

**Purpose**: Automated report generation

**Available Templates**:
- Security Incident Report
- Compliance Summary
- Executive Dashboard
- Threat Intelligence Brief
- Forensics Investigation Report

**Generating Reports**:
1. Navigate to **Reports** module
2. Select template
3. Configure parameters
4. Click **Generate**
5. Download when ready

**Scheduling Reports**:
1. Select template
2. Set frequency (daily/weekly/monthly/quarterly)
3. Choose recipients
4. Enable schedule

---

### Settings Module

**Purpose**: System configuration

**Configuration Areas**:
- System settings
- Notification preferences
- Security policies
- Data retention
- Integration configs

**Notification Channels**:
- Email alerts
- Slack integration
- SMS (critical only)
- Webhook
- In-app notifications

---

## Incident Response

### Incident Classification

**Severity Levels**:
- **Critical**: Active breach, data loss, system down
- **High**: Confirmed malicious activity, high-value target
- **Medium**: Suspicious activity, policy violation
- **Low**: Informational, false positive

### Response Procedures

#### Critical Incident
```
1. Immediate notification to CISO
2. Activate incident response team
3. Isolate affected systems
4. Preserve evidence
5. Begin containment
6. Execute playbook
7. Continuous updates
8. Post-incident review
```

#### High Severity
```
1. Notify security lead
2. Assign senior analyst
3. Begin investigation
4. Contain threat
5. Document timeline
6. Remediate
7. Lessons learned
```

### Escalation Matrix

| Severity | Initial Response | Escalation Time | Escalation To |
|----------|-----------------|-----------------|---------------|
| Critical | Immediate | 15 minutes | CISO |
| High | 15 minutes | 1 hour | Security Manager |
| Medium | 1 hour | 4 hours | Team Lead |
| Low | 4 hours | 24 hours | Shift Lead |

---

## Integration Management

### Wazuh SIEM

**Health Checks**:
- Agent connectivity
- Alert ingestion
- API availability
- Rule updates

**Troubleshooting**:
```bash
# Check agent status
/var/ossec/bin/agent_control -l

# Restart Wazuh manager
systemctl restart wazuh-manager

# View logs
tail -f /var/ossec/logs/ossec.log
```

### MISP Threat Intelligence

**Sync Configuration**:
- Pull events every 15 minutes
- Filter by tag/org
- Auto-publish to detection systems

**Maintenance**:
- Update feeds daily
- Review new events
- Tag and categorize
- Remove stale IOCs

### TheHive Case Management

**Bi-directional Sync**:
- Alerts → Cases
- Case updates → Platform
- Observable sharing
- Task synchronization

---

## Maintenance Procedures

### Weekly Maintenance

**Sunday Night (Change Window)**:
1. Database optimization
2. Log rotation
3. Cache clearing
4. Integration health check
5. Backup verification

```bash
# Weekly maintenance script
#!/bin/bash

# Stop services
systemctl stop cybersoc-backend

# Database maintenance
psql $DATABASE_URL -c "VACUUM ANALYZE;"

# Clear old logs
find /var/log/cybersoc -name "*.log" -mtime +30 -delete

# Restart services
systemctl start cybersoc-backend
```

### Monthly Maintenance

**First Sunday of Month**:
1. Security patches
2. Dependency updates
3. SSL certificate check
4. Backup restore test
5. Performance review
6. User access review

---

## Troubleshooting

### Common Issues

#### Dashboard Not Loading
```
1. Check browser console for errors
2. Verify API connectivity
3. Check backend status
4. Review Nginx logs
5. Clear browser cache
```

#### Integration Disconnected
```
1. Test network connectivity
2. Verify API credentials
3. Check rate limits
4. Review firewall rules
5. Restart integration service
```

#### Slow Performance
```
1. Check database load
2. Review slow queries
3. Monitor memory usage
4. Check disk I/O
5. Scale resources if needed
```

### Log Locations
- Frontend: `./logs/frontend.log`
- Backend: `./logs/backend.log`
- Database: Check Supabase Dashboard
- Nginx: `/var/log/nginx/`
- Wazuh: `/var/ossec/logs/`

---

## Best Practices

### Security Operations

1. **Shift Handover**
   - Document all active incidents
   - Brief incoming analyst
   - Highlight priorities
   - Share context

2. **Ticket Discipline**
   - Update tickets promptly
   - Use standard templates
   - Tag appropriately
   - Close with summary

3. **Communication**
   - Use defined channels
   - Follow escalation procedures
   - Document decisions
   - Share knowledge

### Threat Hunting

1. **Hypothesis-Driven**
   - Start with threat intel
   - Focus on TTPs
   - Document methodology
   - Share findings

2. **Data-Focused**
   - Know your data sources
   - Understand baselines
   - Look for anomalies
   - Validate findings

### Forensics

1. **Evidence Handling**
   - Maintain chain of custody
   - Hash all evidence
   - Document everything
   - Secure storage

2. **Analysis**
   - Use write-blockers
   - Work on copies
   - Timeline events
   - Cross-reference

### Compliance

1. **Continuous Monitoring**
   - Automate controls
   - Regular assessments
   - Track remediation
   - Update evidence

2. **Documentation**
   - Maintain audit trail
   - Store evidence securely
   - Version control policies
   - Regular reviews

---

## Emergency Contacts

### Internal
- **SOC Manager**: +1-555-SOC-0001
- **CISO**: +1-555-SEC-0001
- **IT Operations**: +1-555-OPS-0001
- **Legal**: +1-555-LEG-0001

### External
- **FBI Cyber**: 1-800-CALL-FBI
- **CISA**: 1-888-282-0870
- **Vendor Support**: See integration docs

---

## Appendix

### Keyboard Shortcuts

| Action | Shortcut |
|--------|----------|
| Quick Search | Ctrl/Cmd + K |
| New Incident | Ctrl/Cmd + N |
| Dashboard | Ctrl/Cmd + H |
| Settings | Ctrl/Cmd + , |

### API Documentation
See [API_DOCUMENTATION.md](./API_DOCUMENTATION.md)

### Training Resources
- Platform User Guide: `/docs/user-guide.pdf`
- Video Tutorials: `https://training.cybersoc.io`
- Community Forum: `https://community.cybersoc.io`

### Compliance Templates
- Evidence Collection: `/templates/evidence-template.docx`
- Assessment Report: `/templates/assessment-report.docx`
- Remediation Plan: `/templates/remediation-plan.docx`

---

For questions or support, contact the security operations team or refer to the [Deployment Guide](./DEPLOYMENT_GUIDE.md).
