-- Capture the ticket count before any requested changes for the final sanity check.
SELECT COUNT(*) AS tickets_before FROM tickets
\gset

-- Save existing ticket statuses so the final check can identify unintended changes.
CREATE TEMP TABLE ticket_status_before AS
SELECT id, status FROM tickets;

-- Look up an existing user's actual id for the new ticket.
SELECT id AS insert_user_id
FROM users
ORDER BY id
LIMIT 1
\gset

-- Requirement 1: insert one ticket for an existing user and show the inserted row.
INSERT INTO tickets (user_id, title, description)
VALUES (:'insert_user_id', 'Follow-up on account settings', 'Please confirm the updated account settings are saved.')
RETURNING *;

-- Store the actual generated id of the inserted ticket for later selections.
SELECT currval(pg_get_serial_sequence('public.tickets', 'id')) AS inserted_ticket_id
\gset

-- Capture the ticket count after the insert for the final sanity check.
SELECT COUNT(*) AS tickets_after_insert FROM tickets
\gset

-- Requirement 2: list open, high-priority tickets newest first.
SELECT id, title, created_at
FROM tickets
WHERE status = 'open'
  AND priority = 'high'
ORDER BY created_at DESC, id DESC;

-- Look up the actual id of one existing open ticket, excluding the new ticket.
SELECT id AS ticket_to_resolve
FROM tickets
WHERE status = 'open'
  AND id <> :'inserted_ticket_id'
ORDER BY created_at DESC, id DESC
LIMIT 1
\gset

-- Requirement 3: show the exact ticket selected for resolution before updating it.
SELECT *
FROM tickets
WHERE id = :'ticket_to_resolve';

-- Requirement 3: resolve only the selected ticket and return its updated row.
UPDATE tickets
SET status = 'resolved'
WHERE id = :'ticket_to_resolve'
RETURNING *;

-- Requirement 3: show the selected ticket after the update.
SELECT *
FROM tickets
WHERE id = :'ticket_to_resolve';

-- Look up an actual ticket with no history, excluding the inserted and updated tickets.
SELECT t.id AS ticket_to_delete
FROM tickets AS t
WHERE t.id <> :'inserted_ticket_id'
  AND t.id <> :'ticket_to_resolve'
  AND NOT EXISTS (
      SELECT 1
      FROM ticket_history AS h
      WHERE h.ticket_id = t.id
  )
ORDER BY t.id
LIMIT 1
\gset

-- Requirement 4: show the exact ticket selected for deletion before deleting it.
SELECT *
FROM tickets
WHERE id = :'ticket_to_delete';

-- Requirement 4: confirm the selected ticket has no history rows before deletion.
SELECT COUNT(*) AS history_rows_before_delete
FROM ticket_history
WHERE ticket_id = :'ticket_to_delete';

-- Requirement 4: delete only the selected ticket and return the deleted row.
DELETE FROM tickets
WHERE id = :'ticket_to_delete'
RETURNING *;

-- Requirement 4: confirm the deleted ticket no longer exists.
SELECT *
FROM tickets
WHERE id = :'ticket_to_delete';

-- Capture the ticket count after the delete for the final sanity check.
SELECT COUNT(*) AS tickets_after_delete FROM tickets
\gset

-- Requirement 5(a): show each ticket with its user's name using an inner join.
SELECT t.title, t.status, u.name AS user_name
FROM tickets AS t
INNER JOIN users AS u ON u.id = t.user_id
ORDER BY t.id;

-- Requirement 5(b): list every user and ticket count, including users with none.
SELECT u.id, u.name, COUNT(t.id) AS ticket_count
FROM users AS u
LEFT JOIN tickets AS t ON t.user_id = u.id
GROUP BY u.id, u.name
ORDER BY u.id;

-- Requirement 6(a): count tickets by status, most common status first.
SELECT status, COUNT(*) AS ticket_count
FROM tickets
GROUP BY status
ORDER BY ticket_count DESC, status;

-- Requirement 6(b): count tickets per user, most tickets first.
SELECT u.id, u.name, COUNT(t.id) AS ticket_count
FROM users AS u
LEFT JOIN tickets AS t ON t.user_id = u.id
GROUP BY u.id, u.name
ORDER BY ticket_count DESC, u.id;

-- Requirement 7, page 1: show the newest ten tickets in deterministic order.
SELECT id, title, created_at
FROM tickets
ORDER BY created_at DESC, id DESC
LIMIT 10 OFFSET 0;

-- Requirement 7, page 2: show the next ten tickets in deterministic order.
SELECT id, title, created_at
FROM tickets
ORDER BY created_at DESC, id DESC
LIMIT 10 OFFSET 10;

-- Requirement 7, page 3: show the next ten tickets in deterministic order.
SELECT id, title, created_at
FROM tickets
ORDER BY created_at DESC, id DESC
LIMIT 10 OFFSET 20;

-- Requirement 8: show counts before and after each row-count change.
SELECT :'tickets_before'::integer AS tickets_before,
       :'tickets_after_insert'::integer AS tickets_after_insert,
       :'tickets_after_insert'::integer - :'tickets_before'::integer AS insert_delta,
       :'tickets_after_delete'::integer AS tickets_after_delete,
       :'tickets_after_delete'::integer - :'tickets_after_insert'::integer AS delete_delta,
       :'tickets_after_delete'::integer - :'tickets_before'::integer AS net_delta,
       (:'tickets_after_insert'::integer - :'tickets_before'::integer = 1) AS insert_was_plus_one,
       (:'tickets_after_delete'::integer - :'tickets_after_insert'::integer = -1) AS delete_was_minus_one;

-- Requirement 8: prove only the intended pre-existing ticket changed status.
SELECT COUNT(*) FILTER (
           WHERE t.id IS NOT NULL
             AND original.status IS DISTINCT FROM t.status
       ) AS preexisting_tickets_with_status_changes,
       COALESCE(
           string_agg(original.id::text, ', ' ORDER BY original.id) FILTER (
               WHERE t.id IS NOT NULL
                 AND original.status IS DISTINCT FROM t.status
           ),
           'none'
       ) AS changed_ticket_ids,
       COUNT(*) FILTER (
           WHERE original.id = :'ticket_to_resolve'::integer
             AND t.status = 'resolved'
       ) AS intended_ticket_resolved
FROM ticket_status_before AS original
LEFT JOIN tickets AS t ON t.id = original.id;
