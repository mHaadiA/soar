# CyberSOC Day 25 Data Quality and Parser Hardening Report

**Generated:** Sun Jun 21 06:15:11 AM UTC 2026

## 1. Data Quality Score
 data_quality_score | total_events_24h | parsed_events_24h | enriched_events_24h | avg_parser_quality | open_parser_findings | parser_regression_failed | parser_regression_warnings 
--------------------+------------------+-------------------+---------------------+--------------------+----------------------+--------------------------+----------------------------
              75.00 |              503 |               503 |                 503 |              89.36 |                    2 |                        0 |                          0
(1 row)


## 2. Data Quality by Source
    source    | normalized_source_type | vendor |     product      |     parser_name      | events_24h | parsed_events_24h | enriched_events_24h | with_src_ip | with_dst_ip | with_action | avg_parser_quality |         last_seen          
--------------+------------------------+--------+------------------+----------------------+------------+-------------------+---------------------+-------------+-------------+-------------+--------------------+----------------------------
 e0ae41439945 | wazuh-indexer          | wazuh  | cybersoc_sangfor | wazuh-indexer-alerts |        503 |               503 |                 503 |           0 |           0 |         503 |              89.36 | 2026-06-20 18:39:11.794+00
(1 row)


## 3. Data Quality by Parser
     parser_name      | normalized_source_type | vendor |     product      | events_24h | enriched_events_24h | avg_parser_quality | missing_src_ip | missing_dst_ip | missing_action |         last_seen          
----------------------+------------------------+--------+------------------+------------+---------------------+--------------------+----------------+----------------+----------------+----------------------------
 wazuh-indexer-alerts | wazuh-indexer          | wazuh  | cybersoc_sangfor |        503 |                 503 |              89.36 |            503 |            503 |              0 | 2026-06-20 18:39:11.794+00
(1 row)


## 4. Source Normalization Coverage
 normalized_source_type | vendor |     product      | events_24h | normalized_type_events | vendor_product_events | normalized_type_percent 
------------------------+--------+------------------+------------+------------------------+-----------------------+-------------------------
 wazuh-indexer          | wazuh  | cybersoc_sangfor |        503 |                    503 |                   503 |                  100.00
(1 row)


## 5. Parser Hardening Queue
                         id                          |     finding_area     |                  finding_title                  | source_type |   source_ip   | severity | finding_status | target_date | timeline_status |                                  recommendation                                  
-----------------------------------------------------+----------------------+-------------------------------------------------+-------------+---------------+----------+----------------+-------------+-----------------+----------------------------------------------------------------------------------
 PHF-MISSING-FIELDS-ced37f482123c67ba01f915c77bb1f18 | field_coverage       | Missing normalized fields for source 10.61.3.23 | firewall    | 10.61.3.23    | medium   | open           | 2026-06-18  | overdue         | Enhance parser extraction for src_ip, dst_ip, and event_action where applicable.
 PHF-UNMAPPED-10894a451f2e0a439990718c4bc26399       | source_normalization | Unmapped source type for source 10.50.246.189   |             | 10.50.246.189 | medium   | open           | 2026-06-18  | overdue         | Add log_source_register entry or source normalization rule.
(2 rows)


## 6. Parser Regression Latest Results
            test_name            | source_type |    parser_name     | parser_quality | result_status | missing_fields |            result_summary            
---------------------------------+-------------+--------------------+----------------+---------------+----------------+--------------------------------------
 Fortinet parser required fields | firewall    | fortinet_kv_parser |             95 | pass          |                | Fortinet parser regression executed.
 WAF parser required fields      | waf         | waf_generic_parser |             80 | pass          |                | WAF parser regression executed.
(2 rows)


## 7. Recommended Parser Hardening Actions

- Prioritize sources with high event volume and low parser coverage.
- Add or improve parser logic for missing src_ip, dst_ip, and event_action.
- Ensure Fortinet and WAF parsers pass regression tests after every change.
- Keep log_source_register updated for every new source.
- Align normalized_source_type and normalized_type with SOC taxonomy.
