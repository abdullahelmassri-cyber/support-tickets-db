# Index evaluation results

Database: `support_tickets_db` on `localhost:5432`
Script: `sql/05_index.sql`
The script replaces the performance test data, captures three plans before and three after the index, and reports the index size.
Captured `psql -a` output:

```text
-- Drop the prior test index first so the script can be rerun cleanly.

DROP INDEX IF EXISTS idx_tickets_user_status_created_at;

DROP INDEX


-- Remove earlier synthetic performance test rows before generating a fresh set.

DELETE FROM tickets

WHERE title LIKE 'Performance test ticket %';

DELETE 20000


-- PERFORMANCE TEST DATA: insert 200,000 synthetic tickets with varied users,

-- statuses, priorities, and creation dates spread across more than four months.

WITH existing_users AS (

    SELECT id,

           ROW_NUMBER() OVER (ORDER BY id) - 1 AS user_offset,

           COUNT(*) OVER () AS user_count

    FROM users

)

INSERT INTO tickets (user_id, title, description, status, priority, created_at)

SELECT u.id,

       'Performance test ticket ' || series.n,

       'Synthetic performance test data for index evaluation.',

       CASE series.n % 3

           WHEN 0 THEN 'open'

           WHEN 1 THEN 'in_progress'

           ELSE 'resolved'

       END,

       CASE series.n % 5

           WHEN 0 THEN 'low'

           WHEN 1 THEN 'medium'

           ELSE 'high'

       END,

       NOW() - (series.n * INTERVAL '1 minute')

FROM generate_series(1, 200000) AS series(n)

JOIN existing_users AS u

  ON u.user_offset = (series.n - 1) % u.user_count;

INSERT 0 200000


-- Refresh planner statistics after replacing the performance test data.

ANALYZE tickets;

ANALYZE


-- Look up a real user id for the repeated index test query.

SELECT id AS index_test_user_id

FROM users

ORDER BY id

LIMIT 1

\gset



-- Show the test user selected from the existing users table.

SELECT id, name

FROM users

WHERE id = :'index_test_user_id';

 id |   name
----+-----------
  1 | Maya Chen
(1 row)



-- BEFORE INDEX, run 1 of 3: explain the filtered, ordered, limited query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                              QUERY PLAN
--------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=6263.39..6264.56 rows=10 width=42) (actual time=156.038..159.574 rows=10 loops=1)
   Buffers: shared hit=4012
   ->  Gather Merge  (cost=6263.39..7074.51 rows=6952 width=42) (actual time=156.036..159.571 rows=10 loops=1)
         Workers Planned: 2
         Workers Launched: 2
         Buffers: shared hit=4012
         ->  Sort  (cost=5263.37..5272.06 rows=3476 width=42) (actual time=8.484..8.485 rows=3 loops=3)
               Sort Key: created_at DESC
               Sort Method: top-N heapsort  Memory: 25kB
               Buffers: shared hit=4012
               Worker 0:  Sort Method: quicksort  Memory: 25kB
               Worker 1:  Sort Method: quicksort  Memory: 25kB
               ->  Parallel Seq Scan on tickets  (cost=0.00..5188.25 rows=3476 width=42) (actual time=0.009..7.890 rows=2778 loops=3)
                     Filter: ((user_id = 1) AND (status = 'open'::text))
                     Rows Removed by Filter: 63902
                     Buffers: shared hit=3938
 Planning:
   Buffers: shared hit=37
 Planning Time: 1.785 ms
 Execution Time: 159.600 ms
(20 rows)



-- BEFORE INDEX, run 2 of 3: repeat the identical query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                              QUERY PLAN
--------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=6263.39..6264.56 rows=10 width=42) (actual time=43.203..46.590 rows=10 loops=1)
   Buffers: shared hit=4012
   ->  Gather Merge  (cost=6263.39..7074.51 rows=6952 width=42) (actual time=43.201..46.586 rows=10 loops=1)
         Workers Planned: 2
         Workers Launched: 2
         Buffers: shared hit=4012
         ->  Sort  (cost=5263.37..5272.06 rows=3476 width=42) (actual time=9.977..9.978 rows=3 loops=3)
               Sort Key: created_at DESC
               Sort Method: top-N heapsort  Memory: 25kB
               Buffers: shared hit=4012
               Worker 0:  Sort Method: quicksort  Memory: 25kB
               Worker 1:  Sort Method: quicksort  Memory: 25kB
               ->  Parallel Seq Scan on tickets  (cost=0.00..5188.25 rows=3476 width=42) (actual time=0.006..9.354 rows=2778 loops=3)
                     Filter: ((user_id = 1) AND (status = 'open'::text))
                     Rows Removed by Filter: 63902
                     Buffers: shared hit=3938
 Planning Time: 0.108 ms
 Execution Time: 46.613 ms
(18 rows)



-- BEFORE INDEX, run 3 of 3: repeat the identical query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                              QUERY PLAN
--------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=6263.39..6264.56 rows=10 width=42) (actual time=42.339..46.134 rows=10 loops=1)
   Buffers: shared hit=4012
   ->  Gather Merge  (cost=6263.39..7074.51 rows=6952 width=42) (actual time=42.337..46.130 rows=10 loops=1)
         Workers Planned: 2
         Workers Launched: 2
         Buffers: shared hit=4012
         ->  Sort  (cost=5263.37..5272.06 rows=3476 width=42) (actual time=9.073..9.074 rows=3 loops=3)
               Sort Key: created_at DESC
               Sort Method: top-N heapsort  Memory: 25kB
               Buffers: shared hit=4012
               Worker 0:  Sort Method: quicksort  Memory: 25kB
               Worker 1:  Sort Method: quicksort  Memory: 25kB
               ->  Parallel Seq Scan on tickets  (cost=0.00..5188.25 rows=3476 width=42) (actual time=0.004..8.486 rows=2778 loops=3)
                     Filter: ((user_id = 1) AND (status = 'open'::text))
                     Rows Removed by Filter: 63902
                     Buffers: shared hit=3938
 Planning Time: 0.070 ms
 Execution Time: 46.156 ms
(18 rows)



-- Create the composite index matching the test query's filters and ordering.

CREATE INDEX idx_tickets_user_status_created_at

ON tickets (user_id, status, created_at DESC);

CREATE INDEX


-- Refresh planner statistics after creating the index.

ANALYZE tickets;

ANALYZE


-- AFTER INDEX, run 1 of 3: explain the same filtered, ordered, limited query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                                        QUERY PLAN
-----------------------------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.42..20.02 rows=10 width=42) (actual time=0.075..0.084 rows=10 loops=1)
   Buffers: shared hit=5 read=3
   ->  Index Scan using idx_tickets_user_status_created_at on tickets  (cost=0.42..15950.51 rows=8138 width=42) (actual time=0.074..0.082 rows=10 loops=1)
         Index Cond: ((user_id = 1) AND (status = 'open'::text))
         Buffers: shared hit=5 read=3
 Planning:
   Buffers: shared hit=19 read=1
 Planning Time: 0.236 ms
 Execution Time: 0.098 ms
(9 rows)



-- AFTER INDEX, run 2 of 3: repeat the identical query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                                        QUERY PLAN
-----------------------------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.42..20.02 rows=10 width=42) (actual time=0.034..0.042 rows=10 loops=1)
   Buffers: shared hit=8
   ->  Index Scan using idx_tickets_user_status_created_at on tickets  (cost=0.42..15950.51 rows=8138 width=42) (actual time=0.033..0.040 rows=10 loops=1)
         Index Cond: ((user_id = 1) AND (status = 'open'::text))
         Buffers: shared hit=8
 Planning Time: 0.098 ms
 Execution Time: 0.055 ms
(7 rows)



-- AFTER INDEX, run 3 of 3: repeat the identical query.

EXPLAIN (ANALYZE, BUFFERS)

SELECT id, title, created_at

FROM tickets

WHERE user_id = :'index_test_user_id'

  AND status = 'open'

ORDER BY created_at DESC

LIMIT 10;

                                                                        QUERY PLAN
-----------------------------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.42..20.02 rows=10 width=42) (actual time=0.030..0.038 rows=10 loops=1)
   Buffers: shared hit=8
   ->  Index Scan using idx_tickets_user_status_created_at on tickets  (cost=0.42..15950.51 rows=8138 width=42) (actual time=0.029..0.036 rows=10 loops=1)
         Index Cond: ((user_id = 1) AND (status = 'open'::text))
         Buffers: shared hit=8
 Planning Time: 0.092 ms
 Execution Time: 0.050 ms
(7 rows)



-- Report the size of the new composite index.

SELECT pg_size_pretty(pg_relation_size('idx_tickets_user_status_created_at')) AS index_size;

 index_size
------------
 7960 kB
(1 row)

```

## Comparison

The six actual execution times were:

| Run | Before index (ms) | After index (ms) |
|---:|---:|---:|
| 1 | 159.600 | 0.098 |
| 2 | 46.613 | 0.055 |
| 3 | 46.156 | 0.050 |
| **Median** | **46.613** | **0.055** |

Before the index, PostgreSQL used a parallel sequential scan followed by a sort. After the index, it used an index scan and returned the first 10 rows in index order without a sort. The median fell from 46.613 ms to 0.055 ms in these runs, though the first pre-index run was a clear outlier and cache/run variability means this is not a production performance guarantee.

The index is **7960 kB**. It adds write, WAL, storage, cache, and vacuum overhead for inserts and updates to its key columns; an index on `priority` alone would be weak because its three values match broad portions of the table and are not selective for this query.
