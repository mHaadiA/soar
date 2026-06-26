# CyberSOC Audit Evidence Pack

**Generated:** Mon Jun 22 07:00:08 AM UTC 2026
**Framework / Review:** Automated SOC Governance
**Collected by:** SOC Automation

## 1. Executive SOC KPIs
 report_date | events_24h | alerts_24h | critical_alerts_24h | high_alerts_24h | open_incidents | open_p1_incidents | incident_sla_breached | connected_integrations | onboarded_log_sources | onboarded_endpoints | open_vulnerabilities | critical_vulnerabilities | overdue_remediation_tasks | active_iocs | ioc_matches_24h | soar_pending_review | soar_exported_actions | soc_maturity_score 
-------------+------------+------------+---------------------+-----------------+----------------+-------------------+-----------------------+------------------------+-----------------------+---------------------+----------------------+--------------------------+---------------------------+-------------+-----------------+---------------------+-----------------------+--------------------
 2026-06-22  |          0 |          0 |                   0 |               0 |          14702 |              6884 |                 14701 |                     18 |                     9 |                   0 |                    3 |                        2 |                         3 |           5 |               0 |                   2 |                     0 |               2.86
(1 row)


## 2. SOC Maturity Scorecard
              domain_name              | current_score | target_score | achievement_percent | maturity_level |         owner_name          |                                    improvement_actions                                     
---------------------------------------+---------------+--------------+---------------------+----------------+-----------------------------+--------------------------------------------------------------------------------------------
 Log Collection and Visibility         |             3 |            4 |               75.00 | Defined        | SOC Manager                 | Complete endpoint onboarding, validate AD/Wazuh agent logs, and improve parser coverage.
 Detection Engineering                 |             3 |            4 |               75.00 | Defined        | Detection Engineering       | Tune thresholds, reduce false positives, and add testing dataset for detection validation.
 Incident Response                     |             3 |            4 |               75.00 | Defined        | SOC Manager                 | Operationalize analyst workflow and run tabletop exercises.
 Threat Intelligence                   |             3 |            4 |               75.00 | Defined        | Threat Intelligence Analyst | Configure MISP API key and establish feed quality review process.
 SOAR and Automation                   |             2 |            4 |               50.00 | Repeatable     | SOC Automation Lead         | Integrate controlled push to firewall/WAF/EDR after approval governance is finalized.
 Vulnerability and Exposure Management |             3 |            4 |               75.00 | Defined        | Vulnerability Management    | Import real scanner data and align remediation SLAs with asset criticality.
 Reporting and Governance              |             3 |            4 |               75.00 | Defined        | CISO / CIO Office           | Create weekly executive pack and formal sign-off cadence.
(7 rows)


## 3. Compliance Mapping
 framework_name | control_id | control_title | implementation_status | responsible_team | gap_summary | remediation_plan 
----------------+------------+---------------+-----------------------+------------------+-------------+------------------
(0 rows)


## 4. Log Source Ingestion Evidence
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


## 5. Incident / SLA Evidence
 sla_area |               item_id                |     item_title     | priority | severity | owner_name | sla_status | escalation_required |            due_at             | due_date 
----------+--------------------------------------+--------------------+----------+----------+------------+------------+---------------------+-------------------------------+----------
 incident | INC-24520b5f61088ad3da71517d18748538 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c3adbf407ee6154c80423a7e203c097 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a9603f1f1aad71e54b75a8c4caab3db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-50d459058b164737c13d7ab3a7851c8f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b21e44abf4452cb76fee3e741b77f83a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2621adf5b1fac5011a1422a774d52d2d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b2260bff9381d6b4f056b2196117587f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a8fa309f9f5f0b0954271cb9d4a37b64 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-581f2f9be0c865b4b777cb27f45c09a9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-837ebc64215d16dff43447423e00f363 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-244c29aaa551f0c6c9433434aacd781a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8c7280ecc9cc11a4768c0c638e6b4e4f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-13183e13e87d1d7b865790e174de7bf8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aad0b13bcbd34771f8e4ced8bffd32db | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1a3209fa22870cc68ebde1aaff4821c3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-10fc7486bc9c33c259a359715839494a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8f0e17ffda7e547bdbbf94af76e9961a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a159b3a68fddaa7741f98a8dc66a9e1d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b5bf41594986d9b7634dbf045b8a3c37 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aed9a9e54b731aa383ad2357583e49a7 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1e0899f057f106299f5af75806f8248d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-918ed860dd4eee7fd0a2f4d511fe135d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8a5c68541cfb9fcc8972fc52b5e27f84 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-738df6f3a1f82afc92f76bfcf1c55f18 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-94ed2e620fb08c8129436724e97ff943 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2b4cb42e010998adf4a94492cdc2c42d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-83faef3b2f5c8716a9b1bea2a2a47d4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0fe9011db41c238b9999acb21ef2de5b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b0b2d5e6587dbb4009c56740169f61b4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-25058dee5d0942152a15fb06f9d905cc | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-82932d7e8fefc355c2698f94d4047db0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a4860e295bfd79c77bd537cf5a922d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-cca4f0514f353c3bbfb0b15ec3979e67 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b79dc9484c5fa1fb85f40b5a666ceb9a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-494e88188e94a1625b28aa55e3b71c32 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3e3876c866da3bcfd9e01297f3877729 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8deee2c48159018d8e1a9fdbc50e142e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-072b33e3a19457f0f5f7c6250fac9a08 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b19c5ce7cabb5a23cd3a1f9b75b286d4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-995d4cbf41c07e81cfbfa21b19ecaf20 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6fe35476ff7b7a3bdc83c47d2e7ba417 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-a58b28785611103ef58b489436d8449b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1ec46169820b3fc52a80feb28160d12e | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-ae06cbc7a6ca31542072c7f670bb9c10 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-17787fcde1413790e410159cc05638d9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9fbe25e9c21dd7d4ef0d1ddd34182ffd | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-aaa986a2e0da4877d4ba4cff78f3b16b | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6353b1263a68b8aae8b2d75aca47f405 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-397052c8f043ada606d7bbe3cd8d73cf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3968b2e743c4e3c90e25fd75f5dc2917 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9cb4481ca4e8c2afd9d69f925674a37f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2828522b09affa0d247b79c3c48c5792 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-92a6ccf78238f9da919487d6fd0b392f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-7f092e88ab83eeea4460be63677bb182 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-dd2846b479a28d31436f35032f9c61a6 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-08a2152180f5d64140a7441c1af5197c | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-60e0a9fbc71951079f6e53c12ccc8897 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3df642a6594dc1d838e01a1b4e050cc2 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-18e240fd7a039cacdd5c81e87a452067 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6dde26ef5a166bf6a80bba4c3c7227dd | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-8af60fd57525faefb4fdd97d14a97072 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-995abead202d85fd4945d147c004e576 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-980009f24790e1d71c373c4af0278764 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0762044fea0962c5d2da83c08f25eb9f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4bf74c6194ffbebcbbd66d2aee0f5de8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-28969ab639aa588ace91e4c7cdd0eee9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-5db8fcb258273b387cf4a86bb2fa88dd | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4839fdaeba2e76a13ca952945cf913b9 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-f811d9af0a0520d849ff2e4edbd62a2f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-6438c7d1089eaa5fdb8a4e3815bbdaf3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-0130f7e68f418f17a4df8557c422495d | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3e11af1bd0cd86fd2cb9bebb17021ee3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-7217af45a19a2a256bc1ac1f23ecc716 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b43bbd48ce53aa0819e10851f1543797 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4335b48ec7ace4454c34c2f4bd2f6eee | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-f372e2a0d8b2f51d26911dd288cb0a4a | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-ea3e1c1a826e33b32186867f00dc5387 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-e5d937d0ba6ea4ed5c5d3e9a580633f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-070b1eb3e88d1c09252b393982ac09a7 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-58d594dfcfed547bb2890e3f803d3a82 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-d44e4c49b5259137616802d681441bbf | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b4c37c9df5b578d2e1d724eebfeb02eb | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-3bf5abeb5fc0a3e29259e8f110bcc5b0 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-9a79bcd3d23933f1af2ed1d141ce05ee | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1f2543ccd12b9ab0c63c3f8f027804a8 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-7e3d9b98446bd5c0020f1477213536f4 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-bee661c66dcba43b58bd39e6477a51da | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-43efd848bafec038c2e7a57d8ad63565 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-275bb30de6ac2bcfc4b274995ec27ebe | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-c7ecf93c769343bf06af22eeb0789d9f | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-e3cab2d271284344a018617120176074 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-b3c09a5e045204c5ee1badf6fcb8a985 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1aa8b245a460f325aac1bff72ba1dbb1 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-7e2924ba3e95153777eb56024db51489 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-ef243b07ed654cd2e8feaf3156bfb5ea | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-05399d3d295850e8dca8ab1d88a84564 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1937ee07d84ee1c72d3b9bb8732b4937 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-2f89f123d5697e31f9a49fedb1b1f804 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-1336e5a279ef15aabff51a6b7f3afa12 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
 incident | INC-4f429ac9831cc7e534dcbf1b374c92f3 | Malware or IOC Hit | P1       | critical |            | breached   | t                   | 2026-05-15 21:39:20.495334+00 | 
(100 rows)


## 6. Vulnerability Evidence
 total_findings | open_findings | open_critical | open_high | risk_p1 | exploitable | actively_exploited | ransomware_associated | overdue_findings 
----------------+---------------+---------------+-----------+---------+-------------+--------------------+-----------------------+------------------
              3 |             3 |             2 |         1 |       2 |           3 |                  2 |                     1 |                3
(1 row)


## 7. Threat Intelligence Evidence
 total_iocs | active_iocs | observed_iocs | critical_iocs | high_iocs | expired_iocs | expiring_soon | matches_24h | ioc_alerts_24h | pending_block_requests 
------------+-------------+---------------+---------------+-----------+--------------+---------------+-------------+----------------+------------------------
          6 |           5 |             1 |             2 |         2 |            5 |             0 |           0 |              0 |                      0
(1 row)


## 8. SOAR Evidence
 total_recommendations | pending_review | approved_recommendations | rejected_recommendations | total_executions | pending_export | exported_actions | exports_24h 
-----------------------+----------------+--------------------------+--------------------------+------------------+----------------+------------------+-------------
                     2 |              2 |                        0 |                        0 |                0 |              0 |                0 |           3
(1 row)


## 9. Management Signoffs
     id      | signoff_area |                        signoff_item                         |        required_by_role        | signoff_status | signed_off_by |         signed_off_at         |  due_date  
-------------+--------------+-------------------------------------------------------------+--------------------------------+----------------+---------------+-------------------------------+------------
 SIGNOFF-001 | Go-Live      | CyberSOC production pilot handover accepted                 | SOC Manager                    | pending        |               |                               | 2026-05-25
 SIGNOFF-002 | Operations   | SOC analyst operating procedure accepted                    | SOC Manager                    | signed_off     | SOC Manager   | 2026-05-18 06:34:02.823715+00 | 2026-05-25
 SIGNOFF-003 | Backup       | Final production backup verified and accepted               | Platform Owner                 | pending        |               |                               | 2026-05-25
 SIGNOFF-004 | SOAR         | SOAR export-only containment governance accepted            | SOC Manager / Network Security | pending        |               |                               | 2026-06-01
 SIGNOFF-005 | Compliance   | Initial compliance mapping and audit evidence pack accepted | CISO / Compliance              | pending        |               |                               | 2026-06-01
(5 rows)

