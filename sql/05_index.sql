-- Drop the prior test index first so the script can be rerun cleanly.
DROP INDEX IF EXISTS idx_tickets_user_status_created_at;

-- Remove earlier synthetic performance test rows before generating a fresh set.
DELETE FROM tickets
WHERE title LIKE 'Performance test ticket %';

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

-- Refresh planner statistics after replacing the performance test data.
ANALYZE tickets;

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

-- BEFORE INDEX, run 1 of 3: explain the filtered, ordered, limited query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- BEFORE INDEX, run 2 of 3: repeat the identical query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- BEFORE INDEX, run 3 of 3: repeat the identical query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- Create the composite index matching the test query's filters and ordering.
CREATE INDEX idx_tickets_user_status_created_at
ON tickets (user_id, status, created_at DESC);

-- Refresh planner statistics after creating the index.
ANALYZE tickets;

-- AFTER INDEX, run 1 of 3: explain the same filtered, ordered, limited query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- AFTER INDEX, run 2 of 3: repeat the identical query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- AFTER INDEX, run 3 of 3: repeat the identical query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, created_at
FROM tickets
WHERE user_id = :'index_test_user_id'
  AND status = 'open'
ORDER BY created_at DESC
LIMIT 10;

-- Report the size of the new composite index.
SELECT pg_size_pretty(pg_relation_size('idx_tickets_user_status_created_at')) AS index_size;
