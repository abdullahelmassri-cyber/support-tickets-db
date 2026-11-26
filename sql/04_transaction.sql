-- Look up three distinct existing tickets that are not resolved.
SELECT id AS ticket_a
FROM tickets
WHERE status <> 'resolved'
ORDER BY id
LIMIT 1
\gset

-- Look up a different existing non-resolved ticket for the rollback transaction.
SELECT id AS ticket_b
FROM tickets
WHERE status <> 'resolved'
  AND id <> :'ticket_a'
ORDER BY id
LIMIT 1
\gset

-- Look up another different existing non-resolved ticket for the failure transaction.
SELECT id AS ticket_c
FROM tickets
WHERE status <> 'resolved'
  AND id NOT IN (:'ticket_a', :'ticket_b')
ORDER BY id
LIMIT 1
\gset

-- Save ticket B's original status for the rollback verification.
SELECT status AS ticket_b_original_status
FROM tickets
WHERE id = :'ticket_b'
\gset

-- Save ticket B's original history count for the rollback verification.
SELECT COUNT(*) AS ticket_b_history_before
FROM ticket_history
WHERE ticket_id = :'ticket_b'
\gset

-- Save ticket C's original status for the failed-transaction verification.
SELECT status AS ticket_c_original_status
FROM tickets
WHERE id = :'ticket_c'
\gset

-- Save ticket C's original history count for the failed-transaction verification.
SELECT COUNT(*) AS ticket_c_history_before
FROM ticket_history
WHERE ticket_id = :'ticket_c'
\gset

-- Show the actual ticket selected for transaction 1.
SELECT id, status, title
FROM tickets
WHERE id = :'ticket_a';

-- Transaction 1: begin the update and history insert together.
BEGIN;

-- Transaction 1: resolve ticket A.
UPDATE tickets
SET status = 'resolved'
WHERE id = :'ticket_a';

-- Transaction 1: record the new status for ticket A.
INSERT INTO ticket_history (ticket_id, new_status)
VALUES (:'ticket_a', 'resolved');

-- Transaction 1: show the ticket status and latest history row before commit.
SELECT t.id, t.status, h.new_status, h.changed_at
FROM tickets AS t
JOIN ticket_history AS h ON h.ticket_id = t.id
WHERE t.id = :'ticket_a'
ORDER BY h.id DESC
LIMIT 1;

-- Transaction 1: commit only after the update and history insert both succeed.
COMMIT;

-- Transaction 1: prove the status and history row persisted after commit.
SELECT t.id, t.status, h.new_status, h.changed_at
FROM tickets AS t
JOIN ticket_history AS h ON h.ticket_id = t.id
WHERE t.id = :'ticket_a'
ORDER BY h.id DESC
LIMIT 1;

-- Show the actual ticket selected for transaction 2.
SELECT id, status, title
FROM tickets
WHERE id = :'ticket_b';

-- Transaction 2: begin the update and history insert together.
BEGIN;

-- Transaction 2: resolve ticket B inside the transaction.
UPDATE tickets
SET status = 'resolved'
WHERE id = :'ticket_b';

-- Transaction 2: record the new status for ticket B inside the transaction.
INSERT INTO ticket_history (ticket_id, new_status)
VALUES (:'ticket_b', 'resolved');

-- Transaction 2: show the ticket status and latest history row before rollback.
SELECT t.id, t.status, h.new_status, h.changed_at
FROM tickets AS t
JOIN ticket_history AS h ON h.ticket_id = t.id
WHERE t.id = :'ticket_b'
ORDER BY h.id DESC
LIMIT 1;

-- Transaction 2: roll back both the status update and history insert.
ROLLBACK;

-- Transaction 2: prove the original status and history count remain unchanged.
SELECT t.id,
       t.status,
       COUNT(h.id) AS history_rows_after_rollback,
       :'ticket_b_original_status' AS original_status,
       :'ticket_b_history_before'::bigint AS history_rows_before_rollback,
       (t.status = :'ticket_b_original_status') AS status_unchanged,
       (COUNT(h.id) = :'ticket_b_history_before'::bigint) AS history_unchanged
FROM tickets AS t
LEFT JOIN ticket_history AS h ON h.ticket_id = t.id
WHERE t.id = :'ticket_b'
GROUP BY t.id, t.status;

-- Show the actual ticket selected for transaction 3.
SELECT id, status, title
FROM tickets
WHERE id = :'ticket_c';

-- Transaction 3: begin the update and intentionally invalid history insert together.
BEGIN;

-- Transaction 3: perform a valid status update that must be rolled back after the error.
UPDATE tickets
SET status = 'resolved'
WHERE id = :'ticket_c';

-- Transaction 3: intentionally violate the status CHECK constraint.
INSERT INTO ticket_history (ticket_id, new_status)
VALUES (:'ticket_c', 'not_a_status');

-- Transaction 3: roll back the failed transaction, including the preceding update.
ROLLBACK;

-- Transaction 3: prove the status and history count are unchanged after the error.
SELECT t.id,
       t.status,
       COUNT(h.id) AS history_rows_after_failure,
       :'ticket_c_original_status' AS original_status,
       :'ticket_c_history_before'::bigint AS history_rows_before_failure,
       (t.status = :'ticket_c_original_status') AS status_unchanged,
       (COUNT(h.id) = :'ticket_c_history_before'::bigint) AS history_unchanged
FROM tickets AS t
LEFT JOIN ticket_history AS h ON h.ticket_id = t.id
WHERE t.id = :'ticket_c'
GROUP BY t.id, t.status;
