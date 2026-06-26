# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Fri Jun 12 11:00:23 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                  0 |          0 |                  0.00 |              40.02 |                  0 |             15985 |                           0 |                        0 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-12 11:00:19.114662+00 |       200 |       0.21 |   28.16 |    28.39 |           2711 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-12 11:00:17.411645+00 |       200 |       0.22 |   26.73 |    26.98 |             89 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-12 11:00:19.859413+00 |       401 |       0.23 |   31.36 |    31.61 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-12 11:00:18.347246+00 |       200 |       0.22 |   27.68 |    28.02 |             49 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        65.00 |       209.38 |                    0 | 2026-06-12 11:00:18.347246+00
 /api/executive/metrics |           96 |        48.02 |       106.88 |                    0 | 2026-06-12 11:00:19.114662+00
 /api/health            |           96 |        40.60 |       120.83 |                    0 | 2026-06-12 11:00:17.411645+00
 /api/integrations      |           96 |        32.25 |        65.98 |                    0 | 2026-06-12 11:00:19.859413+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |          0 |          7 | 2026-06-12 02:03:26.217093+00 | 2026-06-12 06:05:18.110914+00 | 2026-06-12 02:03:26.228254+00 | 2026-06-12 06:05:18.118344+00 | 10 GB      |      10984783872
 alerts                       |          1 |         21 | 2026-06-07 03:00:15.315431+00 | 2026-05-14 18:58:17.496345+00 | 2026-06-07 03:00:15.32397+00  | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |       9664 |          0 | 2026-06-07 03:00:15.372539+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-07 03:00:15.473672+00 | 2026-06-11 14:00:48.672344+00 | 3632 kB    |          3719168
 integrations                 |         14 |         50 | 2026-06-07 03:00:15.329493+00 | 2026-06-12 10:10:48.116039+00 | 2026-06-07 03:00:15.335734+00 | 2026-06-12 10:09:48.112949+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1210 |        256 | 2026-06-07 03:00:15.48159+00  | 2026-06-04 12:00:19.310925+00 | 2026-06-07 03:00:15.496335+00 | 2026-06-11 22:30:16.530153+00 | 424 kB     |           434176
 log_source_register          |         17 |         29 | 2026-06-07 03:00:15.339207+00 |                               | 2026-06-07 03:00:15.347125+00 | 2026-06-12 07:30:45.452851+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-12 02:00:03.637231+00 | 2026-06-13 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d | oldest_event | newest_event 
--------------+------------+------------+-----------------------+--------------+--------------
            0 |          0 |          0 |                     0 |              | 
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-12    |                   30 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-12    |                   90 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-12    |                  180 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-12    |                  365 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                          evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+-------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=3, avg_api_latency_ms=47.31
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | due_soon        | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=583917947677.86
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
