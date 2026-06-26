# CyberSOC Governance Meeting Report

**Generated:** Mon Jun 15 07:30:02 AM UTC 2026
**Cadence ID:** GOV-CAD-001
**Chair:** SOC Manager

## 1. Cadence Details
     id      |         cadence_name         |   cadence_type    | frequency | owner_role  | next_due_date | cadence_status |                                                   agenda                                                   |                                  evidence_source                                  
-------------+------------------------------+-------------------+-----------+-------------+---------------+----------------+------------------------------------------------------------------------------------------------------------+-----------------------------------------------------------------------------------
 GOV-CAD-001 | Weekly SOC Operations Review | operations_review | weekly    | SOC Manager | 2026-05-25    | overdue        | Review alerts, incidents, ingestion health, SLA breaches, tuning candidates, and open operational actions. | vw_day21_steady_state_score, vw_sla_monitoring_queue, vw_daily_operations_summary
(1 row)


## 2. Current SOC KPI Snapshot
     id      |         cadence_name         |   cadence_type    | frequency | owner_role  | next_due_date | cadence_status |                                                   agenda                                                   |                                  evidence_source                                  
-------------+------------------------------+-------------------+-----------+-------------+---------------+----------------+------------------------------------------------------------------------------------------------------------+-----------------------------------------------------------------------------------
 GOV-CAD-001 | Weekly SOC Operations Review | operations_review | weekly    | SOC Manager | 2026-05-25    | overdue        | Review alerts, incidents, ingestion health, SLA breaches, tuning candidates, and open operational actions. | vw_day21_steady_state_score, vw_sla_monitoring_queue, vw_daily_operations_summary
(1 row)


## 2. Current SOC KPI Snapshot
 events_24h | alerts_24h | open_incidents | sla_breached_incidents | active_log_sources | stale_log_sources | critical_vulnerabilities | soar_pending_review | tuning_pending_review | open_improvement_items 
------------+------------+----------------+------------------------+--------------------+-------------------+--------------------------+---------------------+-----------------------+------------------------
          0 |          0 |          14701 |                  14701 |                  0 |                17 |                        2 |                   2 |                     0 |                      6
(1 row)


## 3. SLA Queue
 events_24h | alerts_24h | open_incidents | sla_breached_incidents | active_log_sources | stale_log_sources | critical_vulnerabilities | soar_pending_review | tuning_pending_review | open_improvement_items 
------------+------------+----------------+------------------------+--------------------+-------------------+--------------------------+---------------------+-----------------------+------------------------
          0 |          0 |          14701 |                  14701 |                  0 |                17 |                        2 |                   2 |                     0 |                      6
(1 row)


## 3. SLA Queue
 sla_area |               item_id                |     item_title     | priority | severity | owner_name | sla_status | escalation_required |            due_at             | due_date 
----------+--------------------------------------+--------------------+----------+----------+------------+------------+---------------------+-------------------------------+----------
 incident | INC-83faef3b2f5c8716a9b1bea2a2a47d4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-60e0a9fbc71951079f6e53c12ccc8897 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a9603f1f1aad71e54b75a8c4caab3db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4f429ac9831cc7e534dcbf1b374c92f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a8fa309f9f5f0b0954271cb9d4a37b64 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-13183e13e87d1d7b865790e174de7bf8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1a3209fa22870cc68ebde1aaff4821c3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c3adbf407ee6154c80423a7e203c097 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c7280ecc9cc11a4768c0c638e6b4e4f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0fe9011db41c238b9999acb21ef2de5b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-24520b5f61088ad3da71517d18748538 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8deee2c48159018d8e1a9fdbc50e142e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b5bf41594986d9b7634dbf045b8a3c37 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1ec46169820b3fc52a80feb28160d12e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-738df6f3a1f82afc92f76bfcf1c55f18 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2b4cb42e010998adf4a94492cdc2c42d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1e0899f057f106299f5af75806f8248d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aad0b13bcbd34771f8e4ced8bffd32db | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a4860e295bfd79c77bd537cf5a922d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b79dc9484c5fa1fb85f40b5a666ceb9a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8f0e17ffda7e547bdbbf94af76e9961a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-072b33e3a19457f0f5f7c6250fac9a08 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-995d4cbf41c07e81cfbfa21b19ecaf20 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aed9a9e54b731aa383ad2357583e49a7 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-ae06cbc7a6ca31542072c7f670bb9c10 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-918ed860dd4eee7fd0a2f4d511fe135d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8a5c68541cfb9fcc8972fc52b5e27f84 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3968b2e743c4e3c90e25fd75f5dc2917 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-94ed2e620fb08c8129436724e97ff943 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b0b2d5e6587dbb4009c56740169f61b4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
(30 rows)


## 4. Governance Action Queue
 sla_area |               item_id                |     item_title     | priority | severity | owner_name | sla_status | escalation_required |            due_at             | due_date 
----------+--------------------------------------+--------------------+----------+----------+------------+------------+---------------------+-------------------------------+----------
 incident | INC-83faef3b2f5c8716a9b1bea2a2a47d4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-60e0a9fbc71951079f6e53c12ccc8897 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a9603f1f1aad71e54b75a8c4caab3db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4f429ac9831cc7e534dcbf1b374c92f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a8fa309f9f5f0b0954271cb9d4a37b64 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-13183e13e87d1d7b865790e174de7bf8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1a3209fa22870cc68ebde1aaff4821c3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c3adbf407ee6154c80423a7e203c097 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c7280ecc9cc11a4768c0c638e6b4e4f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0fe9011db41c238b9999acb21ef2de5b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-24520b5f61088ad3da71517d18748538 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8deee2c48159018d8e1a9fdbc50e142e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b5bf41594986d9b7634dbf045b8a3c37 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1ec46169820b3fc52a80feb28160d12e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-738df6f3a1f82afc92f76bfcf1c55f18 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2b4cb42e010998adf4a94492cdc2c42d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1e0899f057f106299f5af75806f8248d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aad0b13bcbd34771f8e4ced8bffd32db | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a4860e295bfd79c77bd537cf5a922d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b79dc9484c5fa1fb85f40b5a666ceb9a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8f0e17ffda7e547bdbbf94af76e9961a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-072b33e3a19457f0f5f7c6250fac9a08 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-995d4cbf41c07e81cfbfa21b19ecaf20 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aed9a9e54b731aa383ad2357583e49a7 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-ae06cbc7a6ca31542072c7f670bb9c10 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-918ed860dd4eee7fd0a2f4d511fe135d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8a5c68541cfb9fcc8972fc52b5e27f84 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3968b2e743c4e3c90e25fd75f5dc2917 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-94ed2e620fb08c8129436724e97ff943 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b0b2d5e6587dbb4009c56740169f61b4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
(30 rows)


## 4. Governance Action Queue
 id | action_title | action_area | priority | owner_name | due_date | status | timeline_status 
----+--------------+-------------+----------+------------+----------+--------+-----------------
(0 rows)


## 5. Exception Review Queue
 id | action_title | action_area | priority | owner_name | due_date | status | timeline_status 
----+--------------+-------------+----------+------------+----------+--------+-----------------
(0 rows)


## 5. Exception Review Queue
 id | exception_area | exception_title | risk_level | owner_name | approval_status | expiry_date | exception_lifecycle 
----+----------------+-----------------+------------+------------+-----------------+-------------+---------------------
(0 rows)


## 6. Management Signoffs
 id | exception_area | exception_title | risk_level | owner_name | approval_status | expiry_date | exception_lifecycle 
----+----------------+-----------------+------------+------------+-----------------+-------------+---------------------
(0 rows)


## 6. Management Signoffs
     id      | signoff_area |                        signoff_item                         |        required_by_role        | signoff_status |  due_date  | signoff_lifecycle 
-------------+--------------+-------------------------------------------------------------+--------------------------------+----------------+------------+-------------------
 SIGNOFF-001 | Go-Live      | CyberSOC production pilot handover accepted                 | SOC Manager                    | pending        | 2026-05-25 | overdue
 SIGNOFF-002 | Operations   | SOC analyst operating procedure accepted                    | SOC Manager                    | signed_off     | 2026-05-25 | accepted
 SIGNOFF-003 | Backup       | Final production backup verified and accepted               | Platform Owner                 | pending        | 2026-05-25 | overdue
 SIGNOFF-004 | SOAR         | SOAR export-only containment governance accepted            | SOC Manager / Network Security | pending        | 2026-06-01 | overdue
 SIGNOFF-005 | Compliance   | Initial compliance mapping and audit evidence pack accepted | CISO / Compliance              | pending        | 2026-06-01 | overdue
(5 rows)


## 7. Continuous Improvement
     id      | signoff_area |                        signoff_item                         |        required_by_role        | signoff_status |  due_date  | signoff_lifecycle 
-------------+--------------+-------------------------------------------------------------+--------------------------------+----------------+------------+-------------------
 SIGNOFF-001 | Go-Live      | CyberSOC production pilot handover accepted                 | SOC Manager                    | pending        | 2026-05-25 | overdue
 SIGNOFF-002 | Operations   | SOC analyst operating procedure accepted                    | SOC Manager                    | signed_off     | 2026-05-25 | accepted
 SIGNOFF-003 | Backup       | Final production backup verified and accepted               | Platform Owner                 | pending        | 2026-05-25 | overdue
 SIGNOFF-004 | SOAR         | SOAR export-only containment governance accepted            | SOC Manager / Network Security | pending        | 2026-06-01 | overdue
 SIGNOFF-005 | Compliance   | Initial compliance mapping and audit evidence pack accepted | CISO / Compliance              | pending        | 2026-06-01 | overdue
(5 rows)


## 7. Continuous Improvement
   id   |  improvement_area   |                  finding_title                  | priority |           owner_team           | status | target_date | timeline_status 
--------+---------------------+-------------------------------------------------+----------+--------------------------------+--------+-------------+-----------------
 CI-002 | Endpoint Visibility | Scale Wazuh agent rollout                       | high     | Infrastructure / AD Team       | open   | 2026-06-08  | overdue
 CI-001 | Log Source Coverage | Expand beyond pilot sources                     | high     | SOC / Infrastructure           | open   | 2026-06-17  | due_soon
 CI-004 | Threat Intelligence | Configure MISP/API key                          | medium   | Threat Intelligence Analyst    | open   | 2026-06-08  | overdue
 CI-003 | Vulnerability Feed  | Automate scanner import                         | medium   | Vulnerability Management       | open   | 2026-06-17  | due_soon
 CI-005 | Retention UI        | Connect retention settings UI to backend policy | medium   | Platform Engineering           | open   | 2026-06-17  | due_soon
 CI-006 | SOAR Governance     | Decide export-only vs controlled enforcement    | medium   | SOC Manager / Network Security | open   | 2026-06-17  | due_soon
(6 rows)


## 8. Standard Decisions Required

- Confirm stale/critical log source action plan.
- Confirm incident and vulnerability SLA escalations.
- Confirm SOAR and suppression approvals remain governed.
- Confirm expiring exceptions have owner review.
- Confirm audit evidence gaps and next collection date.
   id   |  improvement_area   |                  finding_title                  | priority |           owner_team           | status | target_date | timeline_status 
--------+---------------------+-------------------------------------------------+----------+--------------------------------+--------+-------------+-----------------
 CI-002 | Endpoint Visibility | Scale Wazuh agent rollout                       | high     | Infrastructure / AD Team       | open   | 2026-06-08  | overdue
 CI-001 | Log Source Coverage | Expand beyond pilot sources                     | high     | SOC / Infrastructure           | open   | 2026-06-17  | due_soon
 CI-004 | Threat Intelligence | Configure MISP/API key                          | medium   | Threat Intelligence Analyst    | open   | 2026-06-08  | overdue
 CI-003 | Vulnerability Feed  | Automate scanner import                         | medium   | Vulnerability Management       | open   | 2026-06-17  | due_soon
 CI-005 | Retention UI        | Connect retention settings UI to backend policy | medium   | Platform Engineering           | open   | 2026-06-17  | due_soon
 CI-006 | SOAR Governance     | Decide export-only vs controlled enforcement    | medium   | SOC Manager / Network Security | open   | 2026-06-17  | due_soon
(6 rows)


## 8. Standard Decisions Required

- Confirm stale/critical log source action plan.
- Confirm incident and vulnerability SLA escalations.
- Confirm SOAR and suppression approvals remain governed.
- Confirm expiring exceptions have owner review.
- Confirm audit evidence gaps and next collection date.
