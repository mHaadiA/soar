# CyberSOC Automated Compliance Status Report

**Generated:** Mon Jun 15 09:01:04 AM UTC 2026
**Period Start:** 2026-05-16
**Period End:** 2026-06-15

## 1. Executive Summary

This report summarizes CyberSOC operational readiness, compliance evidence, governance status, monitoring coverage, detection QA, parser quality, and key gaps requiring management attention.

## 2. Compliance Score
 total_controls | implemented_controls | partial_controls | open_compliance_gaps | completed_evidence_runs | collected_evidence_items | regulator_reports | compliance_implementation_percent 
----------------+----------------------+------------------+----------------------+-------------------------+--------------------------+-------------------+-----------------------------------
             10 |                    9 |                1 |                    4 |                      17 |                      272 |                 8 |                             90.00
(1 row)


## 3. Control Implementation Detail
          framework_name           | control_id |                 control_title                  |      control_domain      | implementation_status |        responsible_team        | evidence_frequency | risk_level | open_gaps 
-----------------------------------+------------+------------------------------------------------+--------------------------+-----------------------+--------------------------------+--------------------+------------+-----------
 CyberSOC Audit Readiness Controls | AUD-001    | Audit evidence retention                       | Audit Readiness          | implemented           | Compliance / SOC               | monthly            | medium     |         0
 CyberSOC Audit Readiness Controls | AUD-002    | Management signoff tracking                    | Governance               | implemented           | SOC Manager / Compliance       | monthly            | medium     |         1
 CyberSOC Governance Controls      | SOC-001    | SOC platform health monitoring                 | Platform Operations      | implemented           | Platform Team                  | daily              | high       |         0
 CyberSOC Governance Controls      | SOC-002    | Log source onboarding and ingestion monitoring | Log Management           | implemented           | SOC / Infrastructure           | daily              | high       |         0
 CyberSOC Governance Controls      | SOC-003    | Parser quality and normalization monitoring    | Data Quality             | implemented           | Detection Engineering          | daily              | medium     |         1
 CyberSOC Governance Controls      | SOC-004    | Detection rule QA and MITRE coverage           | Detection Engineering    | implemented           | Detection Engineering          | weekly             | high       |         1
 CyberSOC Governance Controls      | SOC-005    | Incident and alert review                      | SOC Operations           | implemented           | SOC Manager                    | daily              | high       |         0
 CyberSOC Governance Controls      | SOC-006    | Threat intelligence and IOC lifecycle          | Threat Intelligence      | implemented           | Threat Intelligence Analyst    | daily              | medium     |         0
 CyberSOC Governance Controls      | SOC-007    | SOAR containment governance                    | SOAR / Response          | implemented           | SOC Manager / Network Security | weekly             | high       |         0
 CyberSOC Governance Controls      | SOC-008    | Vulnerability and remediation tracking         | Vulnerability Management | partial               | Vulnerability Management       | weekly             | high       |         1
(10 rows)


## 4. Platform and SOC Operations KPIs
 events_24h | alerts_24h | open_incidents | sla_breached_incidents | active_log_sources | stale_log_sources | critical_vulnerabilities | soar_pending_review | tuning_pending_review | open_improvement_items 
------------+------------+----------------+------------------------+--------------------+-------------------+--------------------------+---------------------+-----------------------+------------------------
          0 |          0 |          14701 |                  14701 |                  0 |                17 |                        2 |                   2 |                     0 |                      6
(1 row)


## 5. Log Source and Ingestion Evidence
               source_name               |  source_ip   |   source_type    | parser_status | onboarding_status | events_24h | parsed_events_24h | latest_event_seen | ingestion_status 
-----------------------------------------+--------------+------------------+---------------+-------------------+------------+-------------------+-------------------+------------------
 Active Directory Domain Controller 01   | 10.50.27.26  | active_directory | planned       | planned           |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 02   | 10.50.27.9   | active_directory | planned       | planned           |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 03   | 10.20.24.12  | active_directory | planned       | planned           |          0 |                 0 |                   | no_events
 FortiAnalyzer                           | 10.61.3.23   | firewall         | active        | onboarded         |          0 |                 0 |                   | no_events
 FortiAnalyzer / FortiGate Firewall Logs | 10.61.3.23   | fortianalyzer    | pending       | completed         |          0 |                 0 |                   | no_events
 FortiAnalyzer Firewall Syslog           | 10.61.3.23   | fortianalyzer    | active        | onboarded         |          0 |                 0 |                   | no_events
 Existing Syslog Source                  | 10.50.30.202 | syslog           | active        | onboarded         |          0 |                 0 |                   | no_events
 Firewall Branch 01                      | 10.10.10.1   | firewall         | pending       | planned           |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              | pending       | in_progress       |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              | active        | onboarded         |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              | pending       | planned           |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              | pending       | planned           |          0 |                 0 |                   | no_events
 DAY24 Synthetic Auth QA Source          | 10.255.24.5  | windows_ad       | active        | onboarded         |          0 |                 0 |                   | no_events
 DAY24 Synthetic Firewall QA Source      | 10.255.24.1  | firewall         | active        | onboarded         |          0 |                 0 |                   | no_events
 DAY24 Synthetic Malware QA Source       | 10.255.24.3  | syslog           | active        | onboarded         |          0 |                 0 |                   | no_events
 DAY24 Synthetic Scan QA Source          | 10.255.24.2  | syslog           | active        | onboarded         |          0 |                 0 |                   | no_events
 DAY24 Synthetic WAF QA Source           | 10.255.24.6  | waf              | active        | onboarded         |          0 |                 0 |                   | no_events
(17 rows)


## 6. Data Quality and Parser Status
 data_quality_score | total_events_24h | parsed_events_24h | enriched_events_24h | avg_parser_quality | open_parser_findings | parser_regression_failed | parser_regression_warnings 
--------------------+------------------+-------------------+---------------------+--------------------+----------------------+--------------------------+----------------------------
               0.00 |                0 |                 0 |                   0 |                    |                    2 |                        0 |                          0
(1 row)


## 7. Detection QA and MITRE Coverage
 enabled_test_cases | latest_total_tests | latest_passed_tests | latest_failed_tests | latest_warning_tests | mitre_coverage_items | unmapped_mitre_items | open_qa_findings 
--------------------+--------------------+---------------------+---------------------+----------------------+----------------------+----------------------+------------------
                  5 |                  5 |                   3 |                   1 |                    1 |                    0 |                    0 |                1
(1 row)


## 8. Threat Intelligence and IOC Lifecycle
 total_iocs | active_iocs | observed_iocs | critical_iocs | high_iocs | expired_iocs | expiring_soon | matches_24h | ioc_alerts_24h | pending_block_requests 
------------+-------------+---------------+---------------+-----------+--------------+---------------+-------------+----------------+------------------------
          6 |           5 |             1 |             2 |         2 |            1 |             4 |           0 |              0 |                      0
(1 row)


## 9. SOAR Governance
 total_recommendations | pending_review | approved_recommendations | rejected_recommendations | total_executions | pending_export | exported_actions | exports_24h 
-----------------------+----------------+--------------------------+--------------------------+------------------+----------------+------------------+-------------
                     2 |              2 |                        0 |                        0 |                0 |              0 |                0 |           3
(1 row)


## 10. Vulnerability and Exposure Risk
 total_findings | open_findings | open_critical | open_high | risk_p1 | exploitable | actively_exploited | ransomware_associated | overdue_findings 
----------------+---------------+---------------+-----------+---------+-------------+--------------------+-----------------------+------------------
              3 |             3 |             2 |         1 |       2 |           3 |                  2 |                     1 |                3
(1 row)


## 11. Governance and Signoff Status
 active_cadences | cadence_due_items | open_governance_actions | exception_attention_items | audit_evidence_items | pending_management_signoffs | open_improvement_items 
-----------------+-------------------+-------------------------+---------------------------+----------------------+-----------------------------+------------------------
               5 |                 4 |                       0 |                         0 |                   27 |                           4 |                      6
(1 row)

     id      | signoff_area |                        signoff_item                         |        required_by_role        | signoff_status |  due_date  | signoff_lifecycle 
-------------+--------------+-------------------------------------------------------------+--------------------------------+----------------+------------+-------------------
 SIGNOFF-001 | Go-Live      | CyberSOC production pilot handover accepted                 | SOC Manager                    | pending        | 2026-05-25 | overdue
 SIGNOFF-002 | Operations   | SOC analyst operating procedure accepted                    | SOC Manager                    | signed_off     | 2026-05-25 | accepted
 SIGNOFF-003 | Backup       | Final production backup verified and accepted               | Platform Owner                 | pending        | 2026-05-25 | overdue
 SIGNOFF-004 | SOAR         | SOAR export-only containment governance accepted            | SOC Manager / Network Security | pending        | 2026-06-01 | overdue
 SIGNOFF-005 | Compliance   | Initial compliance mapping and audit evidence pack accepted | CISO / Compliance              | pending        | 2026-06-01 | overdue
(5 rows)


## 12. Compliance Gap Queue
 control_ref |                               gap_title                               | severity |        owner_team        |                            remediation_plan                            | target_date | gap_status | timeline_status 
-------------+-----------------------------------------------------------------------+----------+--------------------------+------------------------------------------------------------------------+-------------+------------+-----------------
 SOC-004     | Detection QA has failed tests                                         | high     | Detection Engineering    | Review failed test cases, detection thresholds, and promotion scripts. | 2026-05-25  | open       | overdue
 SOC-008     | Control not fully implemented: Vulnerability and remediation tracking | high     | Vulnerability Management | Complete implementation evidence and update control status.            | 2026-06-17  | open       | due_soon
 SOC-003     | Data quality score below target                                       | medium   | Detection Engineering    | Review parser hardening findings and improve field normalization.      | 2026-06-01  | open       | overdue
 AUD-002     | Management signoffs pending                                           | medium   | SOC Manager / Compliance | Review and complete pending management signoffs.                       | 2026-06-01  | open       | overdue
(4 rows)


## 13. Audit Evidence Collection
            id             |        run_started_at         |       run_completed_at        | run_status | total_evidence_items | collected_items | failed_items |                      output_dir                       |                  notes                  
---------------------------+-------------------------------+-------------------------------+------------+----------------------+-----------------+--------------+-------------------------------------------------------+-----------------------------------------
 COMP-EVID-20260615-090040 | 2026-06-15 09:00:41.438436+00 | 2026-06-15 09:01:03.252775+00 | completed  |                   16 |              16 |            0 | reports/compliance-evidence/COMP-EVID-20260615-090040 | Compliance evidence collection started.
 COMP-EVID-20260615-090001 | 2026-06-15 09:00:05.157944+00 | 2026-06-15 09:00:39.887234+00 | completed  |                   16 |              16 |            0 | reports/compliance-evidence/COMP-EVID-20260615-090001 | Compliance evidence collection started.
 COMP-EVID-20260608-090027 | 2026-06-08 09:00:27.908356+00 | 2026-06-08 09:00:46.625875+00 | completed  |                   16 |              16 |            0 | reports/compliance-evidence/COMP-EVID-20260608-090027 | Compliance evidence collection started.
 COMP-EVID-20260608-090001 | 2026-06-08 09:00:03.979914+00 | 2026-06-08 09:00:26.639953+00 | completed  |                   16 |              16 |            0 | reports/compliance-evidence/COMP-EVID-20260608-090001 | Compliance evidence collection started.
 COMP-EVID-20260601-090025 | 2026-06-01 09:00:25.551009+00 | 2026-06-01 09:00:43.575947+00 | completed  |                   16 |              16 |            0 | reports/compliance-evidence/COMP-EVID-20260601-090025 | Compliance evidence collection started.
(5 rows)


## 14. Management Decisions Required

- Review and close open compliance gaps.
- Complete pending management signoffs.
- Confirm SOAR remains export-only unless enforcement is formally approved.
- Confirm vulnerability scanner and MISP feed integration timeline.
- Confirm retention policy and evidence retention period.
