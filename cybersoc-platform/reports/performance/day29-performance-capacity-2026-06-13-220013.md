# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Sat Jun 13 10:00:20 PM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                  0 |          0 |                  0.00 |              41.18 |                  0 |             15885 |                           0 |                        0 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-13 22:00:16.555029+00 |       200 |       1.82 |   33.41 |    33.68 |           2711 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-13 22:00:14.738049+00 |       200 |       0.36 |   28.38 |    28.67 |             89 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-13 22:00:17.304861+00 |       401 |       1.12 |   27.36 |    27.72 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-13 22:00:15.567574+00 |       200 |       0.37 |   24.62 |    24.94 |             49 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        68.55 |       283.78 |                    0 | 2026-06-13 22:00:15.567574+00
 /api/executive/metrics |           96 |        46.38 |       104.12 |                    0 | 2026-06-13 22:00:16.555029+00
 /api/health            |           96 |        41.42 |       206.54 |                    0 | 2026-06-13 22:00:14.738049+00
 /api/integrations      |           96 |        32.18 |        82.38 |                    0 | 2026-06-13 22:00:17.304861+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |          0 |          7 | 2026-06-13 02:04:10.633677+00 | 2026-06-13 06:06:55.252946+00 | 2026-06-13 02:04:10.643958+00 | 2026-06-13 06:06:55.272002+00 | 10 GB      |      10984783872
 alerts                       |          1 |         25 | 2026-06-07 03:00:15.315431+00 | 2026-05-14 18:58:17.496345+00 | 2026-06-07 03:00:15.32397+00  | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      10224 |          0 | 2026-06-07 03:00:15.372539+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-07 03:00:15.473672+00 | 2026-06-11 14:00:48.672344+00 | 3856 kB    |          3948544
 integrations                 |          7 |         34 | 2026-06-07 03:00:15.329493+00 | 2026-06-13 21:26:19.254422+00 | 2026-06-07 03:00:15.335734+00 | 2026-06-13 21:25:19.254651+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1280 |         38 | 2026-06-07 03:00:15.48159+00  | 2026-06-13 03:01:05.276928+00 | 2026-06-07 03:00:15.496335+00 | 2026-06-13 18:01:17.4884+00   | 448 kB     |           458752
 log_source_register          |         17 |         30 | 2026-06-07 03:00:15.339207+00 |                               | 2026-06-07 03:00:15.347125+00 | 2026-06-13 20:30:18.78403+00  | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-13 02:00:04.985654+00 | 2026-06-14 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d | oldest_event | newest_event 
--------------+------------+------------+-----------------------+--------------+--------------
            0 |          0 |          0 |                     0 |              | 
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-13    |                   30 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-13    |                   90 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-13    |                  180 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-13    |                  365 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                          evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+-------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=3, avg_api_latency_ms=47.31
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | due_soon        | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=583918283549.86
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
