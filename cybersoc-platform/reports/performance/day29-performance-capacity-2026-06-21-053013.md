# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Sun Jun 21 05:30:19 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                503 |        503 |                 71.86 |              36.45 |                  0 |             15807 |                           0 |                        4 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-21 05:30:15.527072+00 |       200 |       0.22 |   22.13 |    22.49 |           2721 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-21 05:30:13.988436+00 |       200 |       0.25 |   22.72 |    23.01 |            647 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-21 05:30:16.228933+00 |       401 |       0.24 |   18.56 |    18.86 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-21 05:30:14.788967+00 |       200 |       0.22 |   29.47 |    36.80 |         198513 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        62.86 |       160.60 |                    0 | 2026-06-21 05:30:14.788967+00
 /api/executive/metrics |           96 |        34.21 |        78.86 |                    0 | 2026-06-21 05:30:15.527072+00
 /api/health            |           96 |        29.67 |        77.14 |                    0 | 2026-06-21 05:30:13.988436+00
 /api/integrations      |           96 |        19.65 |        39.32 |                    0 | 2026-06-21 05:30:16.228933+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |        503 |          0 | 2026-06-21 03:01:06.605649+00 | 2026-06-20 18:47:35.702901+00 | 2026-06-21 03:01:06.656078+00 | 2026-06-20 18:47:35.759018+00 | 10 GB      |      10986840064
 alerts                       |          1 |          0 | 2026-06-21 03:01:06.691536+00 | 2026-05-14 18:58:17.496345+00 | 2026-06-21 03:01:06.703462+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      13032 |          0 | 2026-06-21 03:01:06.755029+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-21 03:01:06.909375+00 | 2026-06-20 01:01:04.492153+00 | 4928 kB    |          5046272
 integrations                 |         45 |         40 | 2026-06-21 03:01:06.710176+00 | 2026-06-21 04:50:51.620178+00 | 2026-06-21 03:01:06.716044+00 | 2026-06-21 04:49:51.619845+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1631 |          5 | 2026-06-21 03:01:06.946634+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-21 03:01:06.966851+00 | 2026-06-20 01:01:04.344155+00 | 544 kB     |           557056
 log_source_register          |         17 |         11 | 2026-06-21 03:01:06.720582+00 |                               | 2026-06-21 03:01:06.725076+00 | 2026-06-20 21:30:40.932737+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |         last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                              | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                              | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                              | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                              | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-21 02:00:04.76926+00 | 2026-06-22 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d |        oldest_event        |        newest_event        
--------------+------------+------------+-----------------------+----------------------------+----------------------------
          503 |        503 |        503 |                     0 | 2026-06-20 06:16:11.345+00 | 2026-06-20 18:39:11.794+00
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-21    |                   30 | 10 GB                 |         503.00 |              71.86 |               21842624.38 | 44 GB            | 54 GB                   | watch           | Monitor growth and validate retention jobs.
 2026-06-21    |                   90 | 10 GB                 |         503.00 |              71.86 |               21842624.38 | 132 GB           | 142 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-21    |                  180 | 10 GB                 |         503.00 |              71.86 |               21842624.38 | 263 GB           | 273 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-21    |                  365 | 10 GB                 |         503.00 |              71.86 |               21842624.38 | 534 GB           | 544 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | overdue         | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=584027784843.57
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
