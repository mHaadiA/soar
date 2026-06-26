# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Thu Jun 25 09:00:20 AM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                503 |          0 |                 71.86 |              40.24 |                  0 |             16292 |                           0 |                        4 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-25 09:00:16.106783+00 |       200 |       0.34 |   24.48 |    24.80 |           2717 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-25 09:00:14.449943+00 |       200 |       0.75 |   38.91 |    39.27 |            647 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-25 09:00:16.828851+00 |       401 |       0.22 |   16.42 |    16.75 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-25 09:00:15.273995+00 |       200 |       0.35 |   43.77 |    49.11 |         198513 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        65.54 |       210.10 |                    0 | 2026-06-25 09:00:15.273995+00
 /api/executive/metrics |           96 |        33.40 |        75.55 |                    0 | 2026-06-25 09:00:16.106783+00
 /api/health            |           96 |        28.29 |        82.38 |                    0 | 2026-06-25 09:00:14.449943+00
 /api/integrations      |           96 |        18.11 |        47.17 |                    0 | 2026-06-25 09:00:16.828851+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |        503 |          0 | 2026-06-25 02:03:53.915447+00 | 2026-06-25 06:17:36.304081+00 | 2026-06-25 02:03:53.974689+00 | 2026-06-25 06:17:36.361966+00 | 10 GB      |      10988822528
 alerts                       |          1 |         18 | 2026-06-21 03:01:06.691536+00 | 2026-05-14 18:58:17.496345+00 | 2026-06-21 03:01:06.703462+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      14624 |          0 | 2026-06-21 03:01:06.755029+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-21 03:01:06.909375+00 | 2026-06-24 15:30:31.909422+00 | 5480 kB    |          5611520
 integrations                 |         23 |        275 | 2026-06-21 03:01:06.710176+00 | 2026-06-25 08:05:48.386474+00 | 2026-06-21 03:01:06.716044+00 | 2026-06-25 08:59:49.404119+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1830 |        204 | 2026-06-21 03:01:06.946634+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-21 03:01:06.966851+00 | 2026-06-23 08:30:45.375143+00 | 608 kB     |           622592
 log_source_register          |         17 |         31 | 2026-06-21 03:01:06.720582+00 |                               | 2026-06-21 03:01:06.725076+00 | 2026-06-25 07:30:47.819348+00 | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-25 02:00:04.269616+00 | 2026-06-26 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d |        oldest_event        |        newest_event        
--------------+------------+------------+-----------------------+----------------------------+----------------------------
          503 |          0 |        503 |                     0 | 2026-06-20 06:16:11.345+00 | 2026-06-20 18:39:11.794+00
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-25    |                   30 | 10 GB                 |         503.00 |              71.86 |               21846565.66 | 44 GB            | 54 GB                   | watch           | Monitor growth and validate retention jobs.
 2026-06-25    |                   90 | 10 GB                 |         503.00 |              71.86 |               21846565.66 | 132 GB           | 142 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-25    |                  180 | 10 GB                 |         503.00 |              71.86 |               21846565.66 | 263 GB           | 274 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-25    |                  365 | 10 GB                 |         503.00 |              71.86 |               21846565.66 | 534 GB           | 544 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | overdue         | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=584134342868.71
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
