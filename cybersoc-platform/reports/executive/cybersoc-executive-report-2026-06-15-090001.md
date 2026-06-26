# CyberSOC Executive Management Report

**Generated:** Mon Jun 15 09:00:01 AM UTC 2026
**Reporting period:** Last 7 days / current operational snapshot

## 1. Executive Summary

CyberSOC platform capabilities now include event ingestion, alerting, incident management, threat intelligence, vulnerability risk management, SOAR export-only containment, reporting, and governance dashboards.

## 2. Executive KPIs

 report_date | events_24h | alerts_24h | critical_alerts_24h | high_alerts_24h | open_incidents | open_p1_incidents | incident_sla_breached | connected_integrations | onboarded_log_sources | onboarded_endpoints | open_vulnerabilities | critical_vulnerabilities | overdue_remediation_tasks | active_iocs | ioc_matches_24h | soar_pending_review | soar_exported_actions | soc_maturity_score 
-------------+------------+------------+---------------------+-----------------+----------------+-------------------+-----------------------+------------------------+-----------------------+---------------------+----------------------+--------------------------+---------------------------+-------------+-----------------+---------------------+-----------------------+--------------------
 2026-06-15  |          0 |          0 |                   0 |               0 |          14701 |              6884 |                 14701 |                      3 |                     9 |                   0 |                    3 |                        2 |                         3 |           5 |               0 |                   2 |                     0 |               2.86
(1 row)


## 3. SOC Maturity Scorecard

              domain_name              | current_score | target_score | achievement_percent | maturity_level |         owner_name          
---------------------------------------+---------------+--------------+---------------------+----------------+-----------------------------
 Log Collection and Visibility         |             3 |            4 |               75.00 | Defined        | SOC Manager
 Detection Engineering                 |             3 |            4 |               75.00 | Defined        | Detection Engineering
 Incident Response                     |             3 |            4 |               75.00 | Defined        | SOC Manager
 Threat Intelligence                   |             3 |            4 |               75.00 | Defined        | Threat Intelligence Analyst
 SOAR and Automation                   |             2 |            4 |               50.00 | Repeatable     | SOC Automation Lead
 Vulnerability and Exposure Management |             3 |            4 |               75.00 | Defined        | Vulnerability Management
 Reporting and Governance              |             3 |            4 |               75.00 | Defined        | CISO / CIO Office
(7 rows)


## 4. Top Executive Risks

                                      risk_title                                      |      risk_category       | severity | likelihood | risk_score |          owner_name          |  due_date  | risk_status 
--------------------------------------------------------------------------------------+--------------------------+----------+------------+------------+------------------------------+------------+-------------
 Endpoint and AD telemetry coverage not fully onboarded                               | Visibility               | high     | medium     |         75 | SOC Manager / Infrastructure | 2026-05-31 | overdue
 Containment actions are export-only and not yet integrated with enforcement controls | Response Automation      | medium   | medium     |         60 | SOC Automation Lead          | 2026-06-16 | due_soon
 Scanner integration not yet automated                                                | Vulnerability Management | medium   | medium     |         60 | Vulnerability Management     | 2026-06-16 | due_soon
 Retention policy UI not connected to backend retention jobs                          | Operations               | medium   | medium     |         55 | Platform Engineering         | 2026-06-07 | overdue
 Threat intelligence feed automation pending MISP API key configuration               | Threat Intelligence      | medium   | low        |         45 | Threat Intelligence Analyst  | 2026-06-07 | overdue
(5 rows)


## 5. Compliance Status

 framework_name | implementation_status | controls 
----------------+-----------------------+----------
(0 rows)


## 6. Management Action Tracker

       action_area        |          owner           |             action_required              | priority 
--------------------------+--------------------------+------------------------------------------+----------
 Incident SLA Breach      | SOC Manager              | 14701 incident(s) breached SLA           | high
 Critical Vulnerabilities | Vulnerability Management | 2 critical vulnerability finding(s) open | high
 SOAR Review              | SOC Manager              | 2 SOAR recommendation(s) pending review  | medium
 Endpoint Onboarding      | Infrastructure           | 3 endpoint(s) not onboarded              | medium
(4 rows)


## 7. Recommended Management Decisions

- Approve completion of endpoint and AD telemetry onboarding.
- Approve integration of real vulnerability scanner feeds.
- Approve MISP API key configuration and trusted threat-feed process.
- Review whether SOAR containment should remain export-only or move to controlled API execution.
- Approve SOC operating model: shift handover, daily reporting, weekly executive reporting, and monthly maturity review.

## 8. Current Open Gaps

 framework_name | control_id | control_title | implementation_status | gap_summary | remediation_plan 
----------------+------------+---------------+-----------------------+-------------+------------------
(0 rows)

