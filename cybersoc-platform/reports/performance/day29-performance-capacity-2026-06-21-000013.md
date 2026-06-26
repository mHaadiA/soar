# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Sun Jun 21 12:00:20 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                503 |        503 |                 71.86 |              39.63 |                  0 |             16183 |                           0 |                        4 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-21 00:00:15.714099+00 |       200 |       1.20 |   26.76 |    28.61 |           2721 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-21 00:00:14.117142+00 |       200 |       0.25 |   17.94 |    18.28 |            647 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-21 00:00:16.416499+00 |       401 |       0.34 |   19.06 |    19.41 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-21 00:00:14.889944+00 |       200 |       0.27 |   28.56 |    31.93 |         198513 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        58.78 |       180.31 |                    0 | 2026-06-21 00:00:14.889944+00
 /api/executive/metrics |           96 |        33.68 |        78.86 |                    0 | 2026-06-21 00:00:15.714099+00
 /api/health            |           96 |        30.46 |        81.75 |                    0 | 2026-06-21 00:00:14.117142+00
 /api/integrations      |           96 |        19.43 |        39.32 |                    0 | 2026-06-21 00:00:16.416499+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |        503 |         68 | 2026-06-20 02:05:03.941408+00 | 2026-06-20 18:47:35.702901+00 | 2026-06-20 02:05:03.951348+00 | 2026-06-20 18:47:35.759018+00 | 10 GB      |      10986831872
 alerts                       |          1 |         25 | 2026-06-14 03:00:13.91947+00  | 2026-05-14 18:58:17.496345+00 | 2026-06-14 03:00:13.927423+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10952704
 soc_api_latency_measurements |      12944 |          0 | 2026-06-14 03:00:14.000073+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-14 03:00:14.113805+00 | 2026-06-20 01:01:04.492153+00 | 4896 kB    |          5013504
 integrations                 |         23 |         47 | 2026-06-14 03:00:13.931828+00 | 2026-06-20 23:13:45.66424+00  | 2026-06-14 03:00:13.940821+00 | 2026-06-20 23:12:45.659577+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1620 |        331 | 2026-06-14 03:00:14.119208+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-14 03:00:14.13557+00  | 2026-06-20 01:01:04.344155+00 | 544 kB     |           557056
 log_source_register          |         17 |          7 | 2026-06-14 03:00:13.95619+00  |                               | 2026-06-14 03:00:13.962928+00 | 2026-06-20 21:30:40.932737+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-20 02:00:03.648764+00 | 2026-06-21 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d |        oldest_event        |        newest_event        
--------------+------------+------------+-----------------------+----------------------------+----------------------------
          503 |        503 |        503 |                     0 | 2026-06-20 06:16:11.345+00 | 2026-06-20 18:39:11.794+00
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-21    |                   30 | 10 GB                 |         503.00 |              71.86 |               21842608.10 | 44 GB            | 54 GB                   | watch           | Monitor growth and validate retention jobs.
 2026-06-21    |                   90 | 10 GB                 |         503.00 |              71.86 |               21842608.10 | 132 GB           | 142 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-21    |                  180 | 10 GB                 |         503.00 |              71.86 |               21842608.10 | 263 GB           | 273 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-21    |                  365 | 10 GB                 |         503.00 |              71.86 |               21842608.10 | 534 GB           | 544 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | overdue         | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=584027243001.29
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
