You are working inside the `~/cybersoc-platform` project on an offline Ubuntu 22.04 server.

Goal: complete and configure the CyberSOC platform according to this finalized architecture:

* Wazuh = SIEM data engine / backend telemetry platform.
* Port 8088 app = CyberSOC command-center frontend + SOC workflow layer.
* Wazuh Dashboard on port 5601 remains the deep technical SIEM engineer console.
* CyberSOC 8088 is the SOC command center for management, analysts, incident lifecycle, cases, SOAR approvals, source health, GRC/CERT, executive dashboards and operational workflow.

Current deployed services:

* Wazuh Manager container: `cybersoc-wazuh-manager-1`
* Wazuh Indexer container: `cybersoc-platform-wazuh-indexer-1`
* Wazuh Dashboard container: `cybersoc-wazuh-dashboard-1`
* CyberSOC 8088 UI container: `cybersoc-siem-soar-wazuh-ui`
* CyberSOC 8088 app URL: `http://10.50.35.186:8088/`
* Wazuh Dashboard URL: `http://10.50.35.186:5601/`
* Wazuh Manager should receive:

  * Wazuh agents on `1514/tcp`
  * Agent enrollment on `1515/tcp`
  * Syslog on `514/udp`
* Existing systemd/socat forwarders may be used for host-to-container forwarding.
* Server has no internet. Use only locally available Docker images/packages. Do not run commands that require internet unless guarded and optional.

Core architecture rules:

1. Wazuh is the source of truth for:

   * Telemetry collection
   * Wazuh agents
   * Syslog ingestion
   * Decoders
   * Rules
   * MITRE mapping
   * Security alerts
   * File Integrity Monitoring
   * Vulnerability detection
   * SCA/compliance
   * Endpoint inventory
   * Log indexing

2. CyberSOC 8088 must not replace Wazuh. It must consume Wazuh data through:

   * Wazuh Manager API
   * Wazuh Indexer queries
   * A secure backend/API bridge

3. Do not build fake/demo data.

   * If Wazuh has no alerts, show `No live Wazuh alerts found`.
   * If Wazuh has no agents, show `0 agents`.
   * If Wazuh has no MITRE data, show empty MITRE coverage with clear explanation.
   * Every widget must disclose its source: Wazuh API, Wazuh Indexer, CyberSOC workflow DB, or local config.

4. CyberSOC 8088 should provide:

   * Mission Control Dashboard
   * Alert Console
   * Asset Intelligence
   * Incident & Case Management
   * Source / Integration Health
   * MITRE ATT&CK Coverage
   * Threat Map / Geo View
   * SOAR / Response Approval Queue
   * Executive Dashboard
   * GRC / Audit Readiness
   * Admin / Settings
   * Data Truthfulness panel

5. Incident workflow must follow this lifecycle:

   * New Alert
   * Queued
   * Triaged
   * Assigned
   * Investigating
   * Case Created
   * Incident Confirmed
   * Containment Required
   * Response Pending Approval
   * Response Executed
   * Monitoring
   * Resolved
   * Closed
   * Post-Incident Review

6. Wazuh Dashboard should remain responsible for:

   * Raw event search
   * Rule testing
   * Agent management
   * Vulnerability details
   * FIM details
   * SCA results
   * MITRE details
   * Wazuh settings
   * Indexer/security troubleshooting

7. CyberSOC 8088 should be responsible for:

   * Management overview
   * SOC analyst queue
   * Alert triage
   * Case creation
   * Incident confirmation
   * SLA tracking
   * Approval workflow
   * Response ledger
   * Executive reporting
   * CERT/GRC dashboards
   * Source health monitoring
   * Cross-module correlation
   * Links back to Wazuh for deep-dive

Implementation tasks:

A. Inspect current project structure first.

* Identify current frontend, backend, Docker Compose, Wazuh config, and 8088 deployment files.
* Do not assume paths. Print discovered paths before patching.
* Create timestamped backups under `backups/`.
* Write logs under `reports/cybersoc-command-center/`.

B. Build/complete the CyberSOC backend API bridge.
It must expose at least:

* `GET /cybersoc-api/health`
* `GET /cybersoc-api/overview`
* `GET /cybersoc-api/alerts`
* `GET /cybersoc-api/agents`
* `GET /cybersoc-api/assets`
* `GET /cybersoc-api/sources`
* `POST /cybersoc-api/sources`
* `GET /cybersoc-api/cases`
* `POST /cybersoc-api/cases`
* `PATCH /cybersoc-api/cases/:id`
* `GET /cybersoc-api/incidents`
* `POST /cybersoc-api/incidents`
* `PATCH /cybersoc-api/incidents/:id`
* `GET /cybersoc-api/actions`
* `POST /cybersoc-api/actions`
* `PATCH /cybersoc-api/actions/:id`
* `GET /cybersoc-api/mitre`
* `GET /cybersoc-api/executive`
* `GET /cybersoc-api/grc`
* `GET /cybersoc-api/data-truth`

Backend requirements:

* Read Wazuh Manager API credentials only server-side.
* Read Indexer credentials only server-side.
* Never expose passwords, tokens, secrets, API keys, or internal config contents to the browser.
* Use Wazuh Manager API for agents, manager status, vulnerabilities/SCA where available.
* Use Wazuh Indexer for alerts, aggregations, MITRE mappings, top agents, rule levels, top sources, and timelines.
* Store CyberSOC workflow data locally in a durable store. Prefer PostgreSQL if already available and configured; otherwise use JSON files under `cybersoc-command-center-data/` as a safe offline fallback.
* Every API response must include:

  * `success`
  * `generatedAt`
  * `truth.status`
  * `truth.source`
  * `truth.warnings`
  * `data`
* If Wazuh data is missing, return empty arrays and warnings, not fake records.

C. Build/complete the 8088 frontend.
The UI should be world-class SOC command center style, responsive, dark theme, suitable for a government/enterprise SOC.

Pages and required functionality:

1. Mission Control

* Current posture
* Alerts 24h
* Critical/high alerts
* Active cases
* Confirmed incidents
* Pending SOAR approvals
* Affected assets
* Agent health
* Syslog/source health
* Wazuh API health
* Indexer health
* Top MITRE tactics
* Top rule groups
* Latest Wazuh alerts
* Clear warnings if no alert index exists

2. Alert Console

* Table of live Wazuh alerts
* Severity/level
* Rule ID
* Rule description
* Agent/source
* Timestamp
* MITRE tactic/technique where available
* Status
* Buttons:

  * Open in Wazuh
  * Create Case
  * Mark false positive
  * Suppress duplicate
  * Start playbook / request SOAR action

3. Case Management

* Case list
* Create case from alert
* Assign owner
* SLA due time
* Notes
* Timeline
* Evidence
* Status transitions
* Escalation
* Link back to original alert

4. Incident Management

* Confirm incident from case
* Incident severity
* Impact
* Containment
* Eradication
* Recovery
* Closure
* Post-incident review
* Lessons learned
* Detection improvement notes

5. SOAR / Response

* Playbook catalog
* Approval queue
* Safe mode ON by default
* Kill switch indicator
* Response ledger
* Rollback instructions
* No destructive action should execute without explicit approval and backend-side validation

6. Asset Intelligence

* Wazuh agents
* Status active/disconnected/never connected
* OS
* IP
* Last keepalive
* Vulnerabilities where available
* Asset risk score derived from live alerts + criticality, clearly marked as computed

7. Source / Integration Health

* Wazuh agents
* Syslog sources
* Firewalls/routers/switches/WAF/NDR
* Cloud/identity/app log sources
* Source onboarding wizard
* Show exact setup instructions:

  * Agent manager IP: `10.50.35.186`
  * Agent traffic: `1514/tcp`
  * Enrollment: `1515/tcp`
  * Syslog server: `10.50.35.186`
  * Syslog protocol: UDP
  * Syslog port: `514`
* The wizard may register source metadata in CyberSOC, but actual Wazuh configuration must be done backend-side only with backup, validation and rollback.

8. MITRE ATT&CK Coverage

* Show coverage from Wazuh rule MITRE mappings.
* Tactics and techniques seen in live alerts.
* Gaps and hunting suggestions based only on available data.
* No fake ATT&CK heat map.

9. Threat Map / Geo View

* Use alert source IPs if available.
* If GeoIP enrichment is not configured, show a clear message:
  `Geo map requires source IP and GeoIP enrichment. No fake locations are displayed.`
* Do not invent countries or coordinates.

10. Executive Dashboard

* Risk posture
* Active alerts
* Open cases
* Critical incidents
* Affected assets
* SLA status
* Agent health
* Connector/source health
* Trends from real indexed data
* Management summary
* No fake KPIs.

11. GRC / Audit Readiness

* Wazuh SCA/compliance where available.
* Evidence gaps.
* Control status.
* Audit readiness score only if computed transparently from real checks.

12. Admin / Settings

* Branding
* Tenant
* Safe/live mode
* Wazuh health
* Indexer health
* Data truthfulness
* Retention
* User/RBAC placeholder if not implemented
* Links to Wazuh Dashboard and existing CyberSOC app

D. Wazuh integration and validation.

* Verify Wazuh API connection.
* Verify Wazuh API version.
* Verify Wazuh Indexer cluster health.
* Verify `wazuh-alerts-*` template/index pattern.
* If alert template is missing, provide safe script to load the local Wazuh/Filebeat template into Wazuh Indexer.
* Do not create fake alerts.
* Generate only an optional clearly-labeled test syslog event if needed.

E. Syslog and agent onboarding.
Add UI and backend diagnostics for:

* Host port `1514/tcp`
* Host port `1515/tcp`
* Host port `514/udp`
* Wazuh Manager internal service status
* Socat/systemd forwarder status
* Wazuh remote syslog listener block in `ossec.conf`

If Wazuh config needs modification:

* Detect if `/var/ossec/etc/ossec.conf` is bind-mounted.
* Patch host-mounted file if mounted.
* Otherwise patch inside container using stream write, not `docker cp` if file is busy.
* Always backup first.
* Validate XML before restart.
* Restart Wazuh safely.
* Print rollback command.

F. Docker/Deployment.

* Create or update a dedicated compose file, for example:
  `docker-compose.cybersoc-command-center.yml`
* Preserve current Wazuh Dashboard and existing services.
* Do not break port 5601.
* Port 8088 must serve the CyberSOC Command Center.
* API bridge may run internally on 8099 or similar.
* Use local images only.
* Do not pull from internet.
* Include health checks or at least verification commands.

G. Testing and acceptance criteria.
After implementation, run and report:

1. Container status:

   * Wazuh Manager running
   * Wazuh Indexer healthy
   * Wazuh Dashboard reachable
   * CyberSOC 8088 reachable
   * CyberSOC API bridge reachable

2. API checks:

   * `curl http://127.0.0.1:8088/cybersoc-api/health`
   * `curl http://127.0.0.1:8088/cybersoc-api/overview`
   * Confirm no secrets in API responses.

3. Wazuh checks:

   * Manager API returns protected/online status
   * Indexer cluster health is green/yellow
   * Wazuh alert template/index status reported clearly
   * Agent count displayed from Wazuh
   * Alerts displayed only if real alerts exist

4. UI checks:

   * Every sidebar tab opens
   * Every button either performs real backend action or is clearly disabled with explanation
   * No dead buttons
   * No fake data
   * No hardcoded demo values
   * Case creation works
   * Incident confirmation works
   * SOAR approval request works
   * Source registration works
   * Refresh works
   * Wazuh deep-link works

5. Security checks:

   * Browser cannot see Wazuh API password
   * Browser cannot see Indexer password
   * No secrets in frontend JS
   * No secrets in `/cybersoc-api/health`
   * No direct browser-to-Wazuh API calls
   * Wazuh config changes only through backend/server-side scripts

H. Deliverables.
Produce:

1. One idempotent deployment script:
   `complete-cybersoc-command-center-wazuh-architecture.sh`
2. One rollback script:
   `rollback-cybersoc-command-center-wazuh-architecture.sh`
3. Updated/created backend API files.
4. Updated/created 8088 frontend files.
5. Updated Docker Compose file.
6. Test report under:
   `reports/cybersoc-command-center/final-architecture-validation-latest.txt`
7. Clear final summary:

   * What changed
   * What was backed up
   * What endpoints are available
   * What data is live
   * What remains pending
   * How to add first Linux agent
   * How to add first Windows agent
   * How to add first syslog source

Important constraints:

* Server is offline.
* Do not use internet package downloads.
* Do not delete Wazuh data.
* Do not reset Wazuh credentials unless absolutely necessary.
* Do not expose secrets.
* Do not generate fake/demo SOC data.
* Do not replace Wazuh Dashboard.
* Keep Wazuh as SIEM backend.
* Keep CyberSOC 8088 as command-center workflow frontend.
* All changes must be backup-first, reversible and logged.
