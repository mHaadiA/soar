# CyberSOC Log Taxonomy and Parser Standard

## 1. Purpose

This standard defines how CyberSOC log sources, parser outputs, and normalized fields should be governed.

## 2. Normalized Source Types

Approved normalized_source_type values:

- firewall
- waf
- active_directory
- windows
- linux
- endpoint
- application
- database
- cloud
- syslog
- network
- threat_intel

## 3. Required Common Fields

All parsed events should aim to populate:

- parser_name
- parser_version
- parser_quality
- normalized_source_type
- normalized_type
- normalized_severity
- parsed_fields

## 4. Firewall Required Fields

Firewall events should populate:

- vendor
- product
- device_name
- src_ip
- dst_ip
- event_action
- service_name
- policy_id where available
- src_port and dst_port where available
- application where available

## 5. WAF Required Fields

WAF events should populate:

- src_ip
- dst_ip
- event_action
- url
- http_method
- waf_rule_id
- normalized_severity
- parsed_fields

## 6. Identity / AD Required Fields

Identity events should populate:

- normalized_source_type
- normalized_type
- event_action
- user/account where parser supports it
- source host or IP where available
- parsed_fields

## 7. Parser Quality Scoring

Suggested scoring:

- 90 to 100: excellent parser coverage
- 80 to 89: production acceptable
- 60 to 79: partial parser coverage
- below 60: hardening required

## 8. Governance Rules

- Every new source should be registered in log_source_register.
- Every rollout source should map to a normalized_source_type.
- Parser regression tests should run after parser or detection changes.
- Parser findings should be reviewed weekly.
- Suppression must not be used to hide parser-quality problems.
