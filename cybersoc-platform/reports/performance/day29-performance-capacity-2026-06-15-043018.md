# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Mon Jun 15 04:30:26 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                  0 |          0 |                  0.00 |              59.51 |                  0 |              1061 |                           0 |                        0 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-15 04:30:21.304479+00 |       200 |       0.90 |   28.26 |    28.52 |           2711 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-15 04:30:19.334223+00 |       200 |       0.41 |   27.65 |    28.23 |             89 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-15 04:30:22.025374+00 |       401 |       0.44 |   26.50 |    26.75 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-15 04:30:20.386739+00 |       200 |       0.40 |   47.29 |    47.53 |             49 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/health            |           96 |       107.61 |      6398.60 |                    1 | 2026-06-15 04:30:19.334223+00
 /api/threats           |           96 |        72.80 |       342.20 |                    0 | 2026-06-15 04:30:20.386739+00
 /api/executive/metrics |           96 |        47.75 |       101.94 |                    0 | 2026-06-15 04:30:21.304479+00
 /api/integrations      |           96 |        31.84 |        50.11 |                    0 | 2026-06-15 04:30:22.025374+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |          0 |          0 | 2026-06-15 02:02:59.399821+00 | 2026-06-14 06:01:17.412478+00 | 2026-06-15 02:02:59.409438+00 | 2026-06-14 06:01:17.419684+00 | 10 GB      |      10984775680
 alerts                       |          1 |          3 | 2026-06-14 03:00:13.91947+00  | 2026-05-14 18:58:17.496345+00 | 2026-06-14 03:00:13.927423+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      10712 |          0 | 2026-06-14 03:00:14.000073+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-14 03:00:14.113805+00 | 2026-06-11 14:00:48.672344+00 | 4040 kB    |          4136960
 integrations                 |          7 |         32 | 2026-06-14 03:00:13.931828+00 | 2026-06-15 03:58:16.860757+00 | 2026-06-14 03:00:13.940821+00 | 2026-06-15 03:57:16.859836+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1341 |         52 | 2026-06-14 03:00:14.119208+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-14 03:00:14.13557+00  | 2026-06-13 18:01:17.4884+00   | 464 kB     |           475136
 log_source_register          |         17 |          1 | 2026-06-14 03:00:13.95619+00  |                               | 2026-06-14 03:00:13.962928+00 | 2026-06-15 03:30:16.446448+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-15 02:00:06.026499+00 | 2026-06-16 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d | oldest_event | newest_event 
--------------+------------+------------+-----------------------+--------------+--------------
            0 |          0 |          0 |                     0 |              | 
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-15    |                   30 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-15    |                   90 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-15    |                  180 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-15    |                  365 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | due_soon        | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=583918578461.86
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
