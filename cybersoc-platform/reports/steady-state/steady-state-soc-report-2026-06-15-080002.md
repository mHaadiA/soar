# CyberSOC Steady-State SOC Operations Report

**Generated:** Mon Jun 15 08:00:13 AM UTC 2026

## 1. Current KPI Snapshot

 events_24h | alerts_24h | open_incidents | sla_breached_incidents | active_log_sources | stale_log_sources | critical_vulnerabilities | soar_pending_review | tuning_pending_review | open_improvement_items 
------------+------------+----------------+------------------------+--------------------+-------------------+--------------------------+---------------------+-----------------------+------------------------
          0 |          0 |          14701 |                  14701 |                  0 |                17 |                        2 |                   2 |                     0 |                      6
(1 row)


## 2. SLA Summary

         sla_area          | sla_status | escalation_required | items 
---------------------------+------------+---------------------+-------
 incident                  | breached   | t                   | 14701
 vulnerability_remediation | breached   | t                   |     3
(2 rows)


## 3. SLA Queue

 events_24h | alerts_24h | open_incidents | sla_breached_incidents | active_log_sources | stale_log_sources | critical_vulnerabilities | soar_pending_review | tuning_pending_review | open_improvement_items 
------------+------------+----------------+------------------------+--------------------+-------------------+--------------------------+---------------------+-----------------------+------------------------
          0 |          0 |          14701 |                  14701 |                  0 |                17 |                        2 |                   2 |                     0 |                      6
(1 row)


## 2. SLA Summary

 sla_area |               item_id                |     item_title     | priority | severity | owner_name | sla_status | escalation_required |            due_at             | due_date 
----------+--------------------------------------+--------------------+----------+----------+------------+------------+---------------------+-------------------------------+----------
 incident | INC-6353b1263a68b8aae8b2d75aca47f405 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2828522b09affa0d247b79c3c48c5792 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aaa986a2e0da4877d4ba4cff78f3b16b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3e3876c866da3bcfd9e01297f3877729 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-397052c8f043ada606d7bbe3cd8d73cf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9cb4481ca4e8c2afd9d69f925674a37f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-25058dee5d0942152a15fb06f9d905cc | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4335b48ec7ace4454c34c2f4bd2f6eee | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-f811d9af0a0520d849ff2e4edbd62a2f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-494e88188e94a1625b28aa55e3b71c32 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9fbe25e9c21dd7d4ef0d1ddd34182ffd | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b19c5ce7cabb5a23cd3a1f9b75b286d4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6fe35476ff7b7a3bdc83c47d2e7ba417 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-bee661c66dcba43b58bd39e6477a51da | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-60e0a9fbc71951079f6e53c12ccc8897 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b0b2d5e6587dbb4009c56740169f61b4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-cca4f0514f353c3bbfb0b15ec3979e67 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a8fa309f9f5f0b0954271cb9d4a37b64 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a9603f1f1aad71e54b75a8c4caab3db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-24520b5f61088ad3da71517d18748538 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c3adbf407ee6154c80423a7e203c097 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4f429ac9831cc7e534dcbf1b374c92f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-17787fcde1413790e410159cc05638d9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-13183e13e87d1d7b865790e174de7bf8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1a3209fa22870cc68ebde1aaff4821c3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1e0899f057f106299f5af75806f8248d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c7280ecc9cc11a4768c0c638e6b4e4f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0fe9011db41c238b9999acb21ef2de5b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a58b28785611103ef58b489436d8449b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8deee2c48159018d8e1a9fdbc50e142e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b5bf41594986d9b7634dbf045b8a3c37 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1ec46169820b3fc52a80feb28160d12e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-738df6f3a1f82afc92f76bfcf1c55f18 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2b4cb42e010998adf4a94492cdc2c42d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-82932d7e8fefc355c2698f94d4047db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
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
 incident | INC-d44e4c49b5259137616802d681441bbf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-83faef3b2f5c8716a9b1bea2a2a47d4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a6ccf78238f9da919487d6fd0b392f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
(50 rows)


## 4. Log Source Ingestion Health

         sla_area          | sla_status | escalation_required | items 
---------------------------+------------+---------------------+-------
 incident                  | breached   | t                   | 14701
 vulnerability_remediation | breached   | t                   |     3
(2 rows)


## 3. SLA Queue

               source_name               |  source_ip   |   source_type    | events_24h | parsed_events_24h | latest_event_seen | ingestion_status 
-----------------------------------------+--------------+------------------+------------+-------------------+-------------------+------------------
 Active Directory Domain Controller 01   | 10.50.27.26  | active_directory |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 02   | 10.50.27.9   | active_directory |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 03   | 10.20.24.12  | active_directory |          0 |                 0 |                   | no_events
 FortiAnalyzer                           | 10.61.3.23   | firewall         |          0 |                 0 |                   | no_events
 FortiAnalyzer / FortiGate Firewall Logs | 10.61.3.23   | fortianalyzer    |          0 |                 0 |                   | no_events
 FortiAnalyzer Firewall Syslog           | 10.61.3.23   | fortianalyzer    |          0 |                 0 |                   | no_events
 Existing Syslog Source                  | 10.50.30.202 | syslog           |          0 |                 0 |                   | no_events
 Firewall Branch 01                      | 10.10.10.1   | firewall         |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              |          0 |                 0 |                   | no_events
 DAY24 Synthetic Auth QA Source          | 10.255.24.5  | windows_ad       |          0 |                 0 |                   | no_events
 DAY24 Synthetic Firewall QA Source      | 10.255.24.1  | firewall         |          0 |                 0 |                   | no_events
 DAY24 Synthetic Malware QA Source       | 10.255.24.3  | syslog           |          0 |                 0 |                   | no_events
 DAY24 Synthetic Scan QA Source          | 10.255.24.2  | syslog           |          0 |                 0 |                   | no_events
 DAY24 Synthetic WAF QA Source           | 10.255.24.6  | waf              |          0 |                 0 |                   | no_events
(17 rows)


## 5. Continuous Improvement Queue

 sla_area |               item_id                |     item_title     | priority | severity | owner_name | sla_status | escalation_required |            due_at             | due_date 
----------+--------------------------------------+--------------------+----------+----------+------------+------------+---------------------+-------------------------------+----------
 incident | INC-6353b1263a68b8aae8b2d75aca47f405 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2828522b09affa0d247b79c3c48c5792 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aaa986a2e0da4877d4ba4cff78f3b16b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3e3876c866da3bcfd9e01297f3877729 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-397052c8f043ada606d7bbe3cd8d73cf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9cb4481ca4e8c2afd9d69f925674a37f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-25058dee5d0942152a15fb06f9d905cc | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4335b48ec7ace4454c34c2f4bd2f6eee | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-f811d9af0a0520d849ff2e4edbd62a2f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-494e88188e94a1625b28aa55e3b71c32 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9fbe25e9c21dd7d4ef0d1ddd34182ffd | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b19c5ce7cabb5a23cd3a1f9b75b286d4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6fe35476ff7b7a3bdc83c47d2e7ba417 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-bee661c66dcba43b58bd39e6477a51da | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-60e0a9fbc71951079f6e53c12ccc8897 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b0b2d5e6587dbb4009c56740169f61b4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-cca4f0514f353c3bbfb0b15ec3979e67 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a8fa309f9f5f0b0954271cb9d4a37b64 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a9603f1f1aad71e54b75a8c4caab3db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-24520b5f61088ad3da71517d18748538 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c3adbf407ee6154c80423a7e203c097 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4f429ac9831cc7e534dcbf1b374c92f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-17787fcde1413790e410159cc05638d9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-13183e13e87d1d7b865790e174de7bf8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1a3209fa22870cc68ebde1aaff4821c3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1e0899f057f106299f5af75806f8248d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c7280ecc9cc11a4768c0c638e6b4e4f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0fe9011db41c238b9999acb21ef2de5b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a58b28785611103ef58b489436d8449b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8deee2c48159018d8e1a9fdbc50e142e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b5bf41594986d9b7634dbf045b8a3c37 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1ec46169820b3fc52a80feb28160d12e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-738df6f3a1f82afc92f76bfcf1c55f18 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2b4cb42e010998adf4a94492cdc2c42d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-82932d7e8fefc355c2698f94d4047db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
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
 incident | INC-d44e4c49b5259137616802d681441bbf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-83faef3b2f5c8716a9b1bea2a2a47d4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a6ccf78238f9da919487d6fd0b392f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
(50 rows)


## 4. Log Source Ingestion Health

   id   |  improvement_area   |                  finding_title                  | priority |           owner_team           | status | target_date | timeline_status 
--------+---------------------+-------------------------------------------------+----------+--------------------------------+--------+-------------+-----------------
 CI-002 | Endpoint Visibility | Scale Wazuh agent rollout                       | high     | Infrastructure / AD Team       | open   | 2026-06-08  | overdue
 CI-001 | Log Source Coverage | Expand beyond pilot sources                     | high     | SOC / Infrastructure           | open   | 2026-06-17  | due_soon
 CI-004 | Threat Intelligence | Configure MISP/API key                          | medium   | Threat Intelligence Analyst    | open   | 2026-06-08  | overdue
 CI-003 | Vulnerability Feed  | Automate scanner import                         | medium   | Vulnerability Management       | open   | 2026-06-17  | due_soon
 CI-005 | Retention UI        | Connect retention settings UI to backend policy | medium   | Platform Engineering           | open   | 2026-06-17  | due_soon
 CI-006 | SOAR Governance     | Decide export-only vs controlled enforcement    | medium   | SOC Manager / Network Security | open   | 2026-06-17  | due_soon
(6 rows)


## 6. Recommended Daily Actions

- Review breached and due-soon SLA items.
- Validate active/stale log sources.
- Review high/critical alerts and open incidents.
- Review critical vulnerabilities and overdue remediation tasks.
- Review SOAR and tuning queues.
- Update shift handover and pilot evidence.
               source_name               |  source_ip   |   source_type    | events_24h | parsed_events_24h | latest_event_seen | ingestion_status 
-----------------------------------------+--------------+------------------+------------+-------------------+-------------------+------------------
 Active Directory Domain Controller 01   | 10.50.27.26  | active_directory |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 02   | 10.50.27.9   | active_directory |          0 |                 0 |                   | no_events
 Active Directory Domain Controller 03   | 10.20.24.12  | active_directory |          0 |                 0 |                   | no_events
 FortiAnalyzer                           | 10.61.3.23   | firewall         |          0 |                 0 |                   | no_events
 FortiAnalyzer / FortiGate Firewall Logs | 10.61.3.23   | fortianalyzer    |          0 |                 0 |                   | no_events
 FortiAnalyzer Firewall Syslog           | 10.61.3.23   | fortianalyzer    |          0 |                 0 |                   | no_events
 Existing Syslog Source                  | 10.50.30.202 | syslog           |          0 |                 0 |                   | no_events
 Firewall Branch 01                      | 10.10.10.1   | firewall         |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              |          0 |                 0 |                   | no_events
 WAF 10.50.29.222                        | 10.50.29.222 | waf              |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              |          0 |                 0 |                   | no_events
 WAF 10.61.3.21                          | 10.61.3.21   | waf              |          0 |                 0 |                   | no_events
 DAY24 Synthetic Auth QA Source          | 10.255.24.5  | windows_ad       |          0 |                 0 |                   | no_events
 DAY24 Synthetic Firewall QA Source      | 10.255.24.1  | firewall         |          0 |                 0 |                   | no_events
 DAY24 Synthetic Malware QA Source       | 10.255.24.3  | syslog           |          0 |                 0 |                   | no_events
 DAY24 Synthetic Scan QA Source          | 10.255.24.2  | syslog           |          0 |                 0 |                   | no_events
 DAY24 Synthetic WAF QA Source           | 10.255.24.6  | waf              |          0 |                 0 |                   | no_events
(17 rows)


## 5. Continuous Improvement Queue

   id   |  improvement_area   |                  finding_title                  | priority |           owner_team           | status | target_date | timeline_status 
--------+---------------------+-------------------------------------------------+----------+--------------------------------+--------+-------------+-----------------
 CI-002 | Endpoint Visibility | Scale Wazuh agent rollout                       | high     | Infrastructure / AD Team       | open   | 2026-06-08  | overdue
 CI-001 | Log Source Coverage | Expand beyond pilot sources                     | high     | SOC / Infrastructure           | open   | 2026-06-17  | due_soon
 CI-004 | Threat Intelligence | Configure MISP/API key                          | medium   | Threat Intelligence Analyst    | open   | 2026-06-08  | overdue
 CI-003 | Vulnerability Feed  | Automate scanner import                         | medium   | Vulnerability Management       | open   | 2026-06-17  | due_soon
 CI-005 | Retention UI        | Connect retention settings UI to backend policy | medium   | Platform Engineering           | open   | 2026-06-17  | due_soon
 CI-006 | SOAR Governance     | Decide export-only vs controlled enforcement    | medium   | SOC Manager / Network Security | open   | 2026-06-17  | due_soon
(6 rows)


## 6. Recommended Daily Actions

- Review breached and due-soon SLA items.
- Validate active/stale log sources.
- Review high/critical alerts and open incidents.
- Review critical vulnerabilities and overdue remediation tasks.
- Review SOAR and tuning queues.
- Update shift handover and pilot evidence.
