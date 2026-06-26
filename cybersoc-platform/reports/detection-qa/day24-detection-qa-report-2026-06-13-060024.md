# CyberSOC Day 24 Detection Engineering QA Report

**Generated:** Sat Jun 13 06:00:27 AM UTC 2026

## 1. Detection QA Score
 enabled_test_cases | latest_total_tests | latest_passed_tests | latest_failed_tests | latest_warning_tests | mitre_coverage_items | unmapped_mitre_items | open_qa_findings 
--------------------+--------------------+---------------------+---------------------+----------------------+----------------------+----------------------+------------------
                  5 |                  5 |                   3 |                   1 |                    1 |                    0 |                    0 |                1
(1 row)


## 2. Latest Detection QA Run
           id            |       run_status        | total_tests | passed_tests | failed_tests | warning_tests |        run_started_at         |       run_completed_at        
-------------------------+-------------------------+-------------+--------------+--------------+---------------+-------------------------------+-------------------------------
 DQA-RUN-20260613-060002 | completed_with_failures |           5 |            3 |            1 |             1 | 2026-06-13 06:00:03.885789+00 | 2026-06-13 06:00:20.153172+00
(1 row)


## 3. Latest Test Results
       test_case_id        | rule_id |     expected_alert_title      | expected_severity | synthetic_source_ip | matched_alert_count | result_status |                                               result_summary                                               
---------------------------+---------+-------------------------------+-------------------+---------------------+---------------------+---------------+------------------------------------------------------------------------------------------------------------
 DQA-DET-001-FIREWALL-DENY | DET-001 | Firewall Denied Traffic Burst | medium            | 10.255.24.1         |                   0 | fail          | Expected alert was not observed. Detection rule or promotion script requires review.
 DQA-WAF-BLOCK             | DET-006 | WAF Attack or Block Event     | high              | 10.255.24.6         |                   0 | warning       | No WAF alert observed. This may be acceptable if DET-006 is not implemented as active promotion logic yet.
 DQA-DET-002-PORT-SCAN     | DET-002 | Port Scan Activity            | medium            | 10.255.24.2         |                   1 | pass          | Expected alert observed for synthetic source.
 DQA-DET-003-MALWARE-IOC   | DET-003 | Malware or IOC Hit            | critical          | 10.255.24.3         |                   1 | pass          | Expected alert observed for synthetic source.
 DQA-DET-005-AUTH-BURST    | DET-005 | Authentication Failure Burst  | high              | 10.255.24.5         |                   1 | pass          | Expected alert observed for synthetic source.
(5 rows)


## 4. MITRE Coverage Summary
     mitre_tactic     | rules | enabled_rules 
----------------------+-------+---------------
 Credential Access    |     4 |             4
 Execution            |     3 |             3
 Command and Control  |     3 |             3
 Initial Access       |     3 |             3
 Persistence          |     2 |             2
 Privilege Escalation |     1 |             1
 Discovery            |     1 |             1
(7 rows)


## 5. Detection QA Findings
                         id                          |      finding_area      |                       finding_title                        | rule_id | severity | finding_status |      owner_team       | target_date | timeline_status 
-----------------------------------------------------+------------------------+------------------------------------------------------------+---------+----------+----------------+-----------------------+-------------+-----------------
 DQA-FINDING-FAILED-c98b47d3932be045a8442cf9845fe8c0 | synthetic_test_failure | Synthetic detection test failed: DQA-DET-001-FIREWALL-DENY | DET-001 | medium   | open           | Detection Engineering | 2026-05-25  | overdue
(1 row)


## 6. Recommended Detection Engineering Actions

- Review any failed synthetic test cases.
- Confirm thresholds in promote-alerts.sh for rules that did not trigger.
- Confirm WAF promotion logic if WAF synthetic test shows warning.
- Map unmapped alerts to MITRE tactic/technique.
- Review high-noise tuning candidates before enabling suppressions.
- Expand test cases as new rules are added.
