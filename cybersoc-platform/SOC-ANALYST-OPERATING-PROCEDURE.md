# CyberSOC Analyst Operating Procedure

## 1. Purpose

This SOP defines the daily and shift-based operating procedure for CyberSOC analysts during production pilot and go-live operations.

## 2. Primary Systems

- CyberSOC UI: https://10.50.35.186/
- Grafana: http://10.50.35.186:3002
- PostgreSQL: Docker internal / localhost-bound
- Syslog ingestion: UDP/TCP 5514
- Wazuh agent communication: TCP 1514
- Wazuh enrollment: TCP 1515

## 3. Shift Start Checklist

Run these commands from the CyberSOC server:

    cd /home/sajjad/cybersoc-platform
    ./production-hardening-audit.sh
    ./validate-production-ingestion.sh
    ./analyze-alert-noise.sh

Review the following:

1. API health
2. Container health
3. Log source ingestion health
4. Critical/high alerts
5. Open incidents
6. Parser quality
7. SOAR pending review
8. Vulnerability critical queue
9. Threat intelligence IOC matches
10. Pilot onboarding status

## 4. Alert Handling

For each critical/high alert:

1. Verify source and timestamp.
2. Review parsed fields and raw description.
3. Confirm whether it is duplicate, false positive, suspicious, or confirmed.
4. Escalate confirmed security events to incident workflow.
5. Add notes in the incident or shift handover.

Do not delete alerts during pilot operations.

## 5. Incident Escalation

Escalate immediately for:

- Confirmed malware or IOC hit
- Privileged account change without approved change request
- Repeated authentication failure burst against privileged account
- WAF exploit attempt against critical application
- Firewall activity from known malicious IP
- Endpoint compromise indicators
- Any P1/P2 business service impact

## 6. SOAR and Blocking

SOAR is export-only unless management approves enforcement.

Allowed analyst actions:

    cd /home/sajjad/cybersoc-platform
    ./generate-soar-recommendations.sh
    ./create-soar-executions.sh
    ./generate-containment-exports.sh

Approval action:

    ./soar-action.sh RECOMMENDATION_ID approve "SOC Manager" "Approved after validation"

Do not push blocks directly to firewall/WAF without approved change process.

## 7. Alert Tuning

Review tuning candidates:

    cd /home/sajjad/cybersoc-platform
    ./analyze-alert-noise.sh

Safe actions:

    ./tuning-action.sh TUNE-ID defer "SOC Manager" "Need more evidence"
    ./tuning-action.sh TUNE-ID reject "SOC Manager" "Alert is valid"
    ./tuning-action.sh TUNE-ID suppress-disabled "SOC Manager" "Suppression proposal for review"

Only enable suppression after approval:

    ./tuning-action.sh TUNE-ID suppress-enabled "SOC Manager" "Approved temporary suppression"

## 8. Shift Handover

Each shift must record:

- Major alerts
- Open incidents
- Unhealthy log sources
- New IOC matches
- SOAR pending approvals
- Vulnerability critical items
- Tuning candidates
- Next-shift actions

Generate handover report:

    cd /home/sajjad/cybersoc-platform
    ./generate-shift-handover-report.sh "SHIFT_NAME" "ANALYST_NAME"

Example:

    ./generate-shift-handover-report.sh "Day Shift" "SOC Analyst"

## 9. Daily SOC Manager Review

Run:

    cd /home/sajjad/cybersoc-platform
    ./generate-day19-tuning-report.sh
    ./weekly-executive-report.sh

Review dashboards:

- CyberSOC Executive KPI and Maturity Scorecard
- CyberSOC Alert Tuning and Operational Acceptance
- CyberSOC Production Onboarding and Go-Live Readiness
- CyberSOC Pilot Onboarding
- CyberSOC Threat Intelligence and IOC Lifecycle
- CyberSOC SOAR Automation and Containment
- CyberSOC Day 20 Go-Live Handover and SOC Operations

## 10. Backup and Recovery

Create and verify a backup:

    cd /home/sajjad/cybersoc-platform
    ./backup-production-final.sh
    ./verify-latest-backup.sh

## 11. Event Enrichment

Run Day 9 enrichment manually if needed:

    cd /home/sajjad/cybersoc-platform
    ./enrich-events.sh
    ./promote-enriched-alerts-locked.sh
    ./day9-functional-self-test.sh

## 12. Threat Intelligence

Run TI workflow:

    cd /home/sajjad/cybersoc-platform
    ./threat-intel-runner.sh

Request an IOC block review:

    ./request-block-ioc.sh IOC_VALUE firewall "Reason for block request"

## 13. Vulnerability Management

Run vulnerability workflow:

    cd /home/sajjad/cybersoc-platform
    ./vulnerability-management-runner.sh

Import vulnerability scanner CSV:

    ./import-vulnerability-csv.sh imports/vulnerabilities/file.csv

## 14. Pilot Onboarding

Validate ingestion:

    cd /home/sajjad/cybersoc-platform
    ./validate-production-ingestion.sh

Collect pilot evidence:

    ./collect-pilot-evidence.sh PILOT-ID

Mark pilot status:

    ./pilot-action.sh PILOT-ID start "Pilot started"
    ./pilot-action.sh PILOT-ID pass "Evidence validated"
    ./pilot-action.sh PILOT-ID complete "Accepted for production monitoring"

## 15. Current Known Limitations

- SOAR is export-only.
- MISP requires API key configuration.
- Scanner integration is CSV/API-ready but may not yet have live scanner feed.
- Retention UI is not yet connected to backend retention policy.
- Wazuh endpoint visibility depends on agent onboarding.
- Suppression rules should not be enabled without SOC Manager approval.

## 16. Emergency Contacts / Escalation

- SOC Manager
- Infrastructure Team
- Network Security Team
- Application Security Team
- AD / IAM Team
- Vulnerability Management Team
- CIO / CISO Office

