# CyberSOC Day 29 Performance, Retention, and Capacity Report

**Generated:** Tue Jun 23 02:00:20 PM UTC 2026

## 1. Performance Score
 database_size | threat_events_rows | events_24h | avg_events_per_day_7d | avg_api_latency_ms | slow_api_endpoints | dead_tuples_total | old_events_beyond_retention | capacity_attention_items | open_performance_actions 
---------------+--------------------+------------+-----------------------+--------------------+--------------------+-------------------+-----------------------------+--------------------------+--------------------------
 10 GB         |                503 |          0 |                 71.86 |              36.68 |                  0 |             15789 |                           0 |                        4 |                        2
(1 row)


## 2. Latest API Latency
        endpoint        |          measured_at          | http_code | connect_ms | ttfb_ms | total_ms | response_bytes | latency_status |                                          notes                                          
------------------------+-------------------------------+-----------+------------+---------+----------+----------------+----------------+-----------------------------------------------------------------------------------------
 /api/executive/metrics | 2026-06-23 14:00:15.953856+00 |       200 |       0.26 |   22.63 |    22.85 |           2717 | normal         | Endpoint healthy and within 2 seconds.
 /api/health            | 2026-06-23 14:00:14.324976+00 |       200 |       0.24 |   16.86 |    17.85 |            647 | normal         | Endpoint healthy and within 2 seconds.
 /api/integrations      | 2026-06-23 14:00:16.657093+00 |       401 |       0.35 |   16.58 |    16.92 |             29 | auth_required  | Endpoint requires token. Set TOKEN environment variable for authenticated latency test.
 /api/threats           | 2026-06-23 14:00:15.122739+00 |       200 |       0.21 |   24.23 |    29.65 |         198513 | normal         | Endpoint healthy and within 2 seconds.
(4 rows)


## 3. API Latency Summary 24h
        endpoint        | measurements | avg_total_ms | max_total_ms | problem_measurements |         last_measured         
------------------------+--------------+--------------+--------------+----------------------+-------------------------------
 /api/threats           |           96 |        62.87 |       142.00 |                    0 | 2026-06-23 14:00:15.122739+00
 /api/executive/metrics |           96 |        32.16 |        64.92 |                    0 | 2026-06-23 14:00:15.953856+00
 /api/health            |           96 |        28.75 |       153.48 |                    0 | 2026-06-23 14:00:14.324976+00
 /api/integrations      |           96 |        18.16 |        27.75 |                    0 | 2026-06-23 14:00:16.657093+00
(4 rows)


## 4. Database Table Health
          table_name          | n_live_tup | n_dead_tup |          last_vacuum          |        last_autovacuum        |         last_analyze          |       last_autoanalyze        | total_size | total_size_bytes 
------------------------------+------------+------------+-------------------------------+-------------------------------+-------------------------------+-------------------------------+------------+------------------
 threat_events                |        503 |          0 | 2026-06-23 02:00:53.922334+00 | 2026-06-23 06:16:59.392229+00 | 2026-06-23 02:00:53.967326+00 | 2026-06-23 06:16:59.449842+00 | 10 GB      |      10989207552
 alerts                       |          1 |         10 | 2026-06-21 03:01:06.691536+00 | 2026-05-14 18:58:17.496345+00 | 2026-06-21 03:01:06.703462+00 | 2026-05-30 06:01:08.376471+00 | 10 MB      |         10944512
 soc_api_latency_measurements |      13936 |          0 | 2026-06-21 03:01:06.755029+00 | 2026-06-06 06:01:21.793699+00 | 2026-06-21 03:01:06.909375+00 | 2026-06-20 01:01:04.492153+00 | 5248 kB    |          5373952
 integrations                 |         45 |         18 | 2026-06-21 03:01:06.710176+00 | 2026-06-23 13:42:05.262179+00 | 2026-06-21 03:01:06.716044+00 | 2026-06-23 13:41:05.260209+00 | 1232 kB    |          1261568
 soc_performance_snapshots    |       1744 |        118 | 2026-06-21 03:01:06.946634+00 | 2026-06-13 03:01:05.276928+00 | 2026-06-21 03:01:06.966851+00 | 2026-06-23 08:30:45.375143+00 | 584 kB     |           598016
 log_source_register          |         17 |          8 | 2026-06-21 03:01:06.720582+00 |                               | 2026-06-21 03:01:06.725076+00 | 2026-06-23 14:00:05.59407+00  | 88 kB      |            90112
(6 rows)


## 5. Retention Verification
           id            |          policy_name          |  table_name   | retention_days | enabled |          last_run_at          |      next_run_at       
-------------------------+-------------------------------+---------------+----------------+---------+-------------------------------+------------------------
 RET-ALERTS              |                               | alerts        |             90 | t       |                               | 
 RET-AUDIT-LOG           |                               | audit_log     |            365 | t       |                               | 
 RET-INCIDENTS           |                               | incidents     |            365 | t       |                               | 
 RET-THREAT-EVENTS       |                               | threat_events |              1 | t       |                               | 
 RETENTION-THREAT-EVENTS | Threat Events / Log Retention | threat_events |             30 | t       | 2026-06-23 02:00:03.830938+00 | 2026-06-24 02:00:00+00
(5 rows)

 total_events | events_24h | events_30d | events_older_than_30d |        oldest_event        |        newest_event        
--------------+------------+------------+-----------------------+----------------------------+----------------------------
          503 |          0 |        503 |                     0 | 2026-06-20 06:16:11.345+00 | 2026-06-20 18:39:11.794+00
(1 row)


## 6. Capacity Forecast
 forecast_date | forecast_window_days | current_database_size | current_events | avg_events_per_day | estimated_bytes_per_event | estimated_growth | projected_database_size | capacity_status |                         recommendation                         
---------------+----------------------+-----------------------+----------------+--------------------+---------------------------+------------------+-------------------------+-----------------+----------------------------------------------------------------
 2026-06-23    |                   30 | 10 GB                 |         503.00 |              71.86 |               21847331.12 | 44 GB            | 54 GB                   | watch           | Monitor growth and validate retention jobs.
 2026-06-23    |                   90 | 10 GB                 |         503.00 |              71.86 |               21847331.12 | 132 GB           | 142 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-23    |                  180 | 10 GB                 |         503.00 |              71.86 |               21847331.12 | 263 GB           | 274 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
 2026-06-23    |                  365 | 10 GB                 |         503.00 |              71.86 |               21847331.12 | 534 GB           | 544 GB                  | attention       | Plan storage expansion, partitioning, or retention tightening.
(4 rows)


## 7. Performance Action Queue
             id             |   action_area   |             action_title              | severity |         owner_team         | action_status | target_date | timeline_status |                                     recommendation                                      |                           evidence                           
----------------------------+-----------------+---------------------------------------+----------+----------------------------+---------------+-------------+-----------------+-----------------------------------------------------------------------------------------+--------------------------------------------------------------
 PERF-ACTION-SLOW-API       | API Performance | Slow or failed API endpoints detected | medium   | Platform Team              | open          | 2026-05-25  | overdue         | Review backend/API shim logs, database query latency, and NGINX proxy timeout settings. | Slow endpoints in last snapshot=1, avg_api_latency_ms=377.40
 PERF-ACTION-CAPACITY-WATCH | Capacity        | Capacity forecast requires attention  | medium   | Platform Team / Management | open          | 2026-06-18  | overdue         | Plan storage expansion, partitioning, or retention tightening.                          | Forecast window=365, projected=584154312624.14
(2 rows)


## 8. Recommended Actions

- Review any slow API endpoints.
- Confirm retention job removes data older than 30 days.
- Monitor database size and forecasted growth.
- Run safe optimization after high ingestion or large cleanup.
- Consider table partitioning if event volume grows significantly.
