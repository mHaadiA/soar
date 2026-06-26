# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Tue Jun 16 03:00:21 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                  0 |          0 |                  0.00 |              41.54 |                  0 |             15730 |                           0 |                        0 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-16 03:00:17.371428+00 |       200 |       0.35 |   30.63 |    30.89 |           2711 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-16 03:00:15.596576+00 |       200 |       0.33 |   26.55 |    26.88 |             89 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-16 03:00:18.088723+00 |       401 |       0.26 |   23.12 |    23.35 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-16 03:00:16.426995+00 |       200 |       0.22 |   28.37 |    29.30 |             49 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        66.57 |       163.71 |                    0 | 2026-06-16 03:00:16.426995+00
 /api/executive/metrics |           96 |        50.42 |       145.14 |                    0 | 2026-06-16 03:00:17.371428+00
 /api/health            |           96 |        49.46 |       198.83 |                    0 | 2026-06-16 03:00:15.596576+00
 /api/integrations      |           96 |        32.12 |        64.06 |                    0 | 2026-06-16 03:00:18.088723+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |          0 |          0 | 2026-06-16 02:02:52.306706+00 | 2026-06-15 06:03:18.255535+00 | 2026-06-16 02:02:52.31658+00  | 2026-06-15 06:03:18.264586+00 | 10 GB      |      10984775680
 alerts                       |          1 |          7 | 2026-06-14 03:00:13.91947+00  | 2026-05-14 18:58:17.496345+00 | 2026-06-14 03:00:13.927423+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      11072 |          0 | 2026-06-14 03:00:14.000073+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-14 03:00:14.113805+00 | 2026-06-11 14:00:48.672344+00 | 4192 kB    |          4292608
 integrations                 |          7 |         43 | 2026-06-14 03:00:13.931828+00 | 2026-06-16 02:17:32.920341+00 | 2026-06-14 03:00:13.940821+00 | 2026-06-16 02:16:32.929203+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1386 |         97 | 2026-06-14 03:00:14.119208+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-14 03:00:14.13557+00  | 2026-06-16 00:00:32.444829+00 | 472 kB     |           483328
 log_source_register          |         17 |          0 | 2026-06-14 03:00:13.95619+00  |                               | 2026-06-14 03:00:13.962928+00 | 2026-06-15 21:00:30.702867+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-16 02:00:04.473477+00 | 2026-06-17 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d | oldest_event | newest_event 
--------------+------------+------------+-----------------------+--------------+--------------
            0 |          0 |          0 |                     0 |              | 
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-16    |                   30 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-16    |                   90 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-16    |                  180 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-16    |                  365 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | due_soon        | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=583918906141.86
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
