# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Thu Jun 18 10:30:23 PM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                  0 |          0 |                  0.00 |              46.53 |                  0 |             16112 |                           0 |                        0 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-18 22:30:19.089417+00 |       200 |       0.41 |   27.68 |    27.97 |           2711 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-18 22:30:17.121952+00 |       200 |       0.49 |   42.14 |    42.43 |             89 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-18 22:30:19.904971+00 |       401 |       0.32 |   34.88 |    35.16 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-18 22:30:18.171341+00 |       200 |       0.43 |   29.86 |    30.12 |             49 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        60.93 |       172.13 |                    0 | 2026-06-18 22:30:18.171341+00
 /api/executive/metrics |           96 |        46.38 |        99.14 |                    0 | 2026-06-18 22:30:19.089417+00
 /api/health            |           96 |        44.10 |       175.36 |                    0 | 2026-06-18 22:30:17.121952+00
 /api/integrations      |           96 |        32.20 |        70.01 |                    0 | 2026-06-18 22:30:19.904971+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |          0 |          7 | 2026-06-18 02:04:54.124743+00 | 2026-06-18 06:06:39.698714+00 | 2026-06-18 02:04:54.134885+00 | 2026-06-18 06:06:39.708215+00 | 10 GB      |      10984783872
 alerts                       |          1 |         19 | 2026-06-14 03:00:13.91947+00  | 2026-05-14 18:58:17.496345+00 | 2026-06-14 03:00:13.927423+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10952704
 soc_api_latency_measurements |      12152 |          0 | 2026-06-14 03:00:14.000073+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-14 03:00:14.113805+00 | 2026-06-16 22:30:31.655415+00 | 4584 kB    |          4694016
 integrations                 |         14 |         19 | 2026-06-14 03:00:13.931828+00 | 2026-06-18 22:11:35.660253+00 | 2026-06-14 03:00:13.940821+00 | 2026-06-18 22:10:35.643387+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1521 |        232 | 2026-06-14 03:00:14.119208+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-14 03:00:14.13557+00  | 2026-06-17 23:30:56.444046+00 | 520 kB     |           532480
 log_source_register          |         17 |         26 | 2026-06-14 03:00:13.95619+00  |                               | 2026-06-14 03:00:13.962928+00 | 2026-06-18 21:00:34.488506+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-18 02:00:06.167262+00 | 2026-06-19 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d | oldest_event | newest_event 
--------------+------------+------------+-----------------------+--------------+--------------
            0 |          0 |          0 |                     0 |              | 
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-18    |                   30 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-18    |                   90 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-18    |                  180 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
 2026-06-18    |                  365 | 10 GB                 |           0.00 |               0.00 |                      0.00 | 0 bytes          | 10 GB                   | normal          | No recent events. Validate ingestion before capacity planning.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | due_soon        | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=583919848221.86
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
