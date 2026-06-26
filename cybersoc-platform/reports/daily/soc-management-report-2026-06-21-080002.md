# CyberSOC Daily Management Report

**Generated:** Sun Jun 21 08:00:02 AM UTC 2026

## 1. Executive KPIs

 report_date | events_24h | alerts_24h | critical_alerts_24h | high_alerts_24h | incidents_24h | open_incidents | open_p1_incidents | open_p2_incidents | connected_integrations | onboarded_sources | pending_sources | sla_breached | sla_at_risk 
-------------+------------+------------+---------------------+-----------------+---------------+----------------+-------------------+-------------------+------------------------+-------------------+-----------------+--------------+-------------
 2026-06-21  |        428 |          0 |                   0 |               0 |             0 |          14702 |              6884 |               357 |                     18 |                 9 |               8 |        14701 |           0
(1 row)


## 2. Top Alert Types - Last 24 Hours

 rule_id | title | severity | mitre_tactic | mitre_technique | alerts | last_seen 
---------+-------+----------+--------------+-----------------+--------+-----------
(0 rows)


## 3. Top Event Sources - Last 24 Hours

    source    | events |         last_seen          
--------------+--------+----------------------------
 e0ae41439945 |    428 | 2026-06-20 18:39:11.794+00
(1 row)


## 4. Open / Recent Incidents

   incident_number   |                  title                   | priority | severity | status | assigned_to | sla_status 
---------------------+------------------------------------------+----------+----------+--------+-------------+------------
 INC-20260619-2C5ABD | Sangfor security/platform event detected | P3       | medium   | open   |             | within_sla
(1 row)


## 5. Analyst Queue

    task_type    |                title                | priority | assigned_to | status |            due_at             
-----------------+-------------------------------------+----------+-------------+--------+-------------------------------
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
 incident_triage | Triage incident: Malware or IOC Hit | P1       | SOC Tier-2  | open   | 2026-05-16 09:09:01.732188+00
(20 rows)


## 6. Management Notes

- Review P1/P2 incidents and breached SLA items.
- Confirm firewall, WAF, EDR, and other log sources remain active.
- Confirm analyst handover is completed at shift change.
- Escalate unresolved critical incidents to SOC Manager / CIO as per escalation matrix.
