# Support tickets query results

Database: `support_tickets_db` on `localhost:5432`
Script: `sql/03_queries.sql`
The following is the captured `psql -a` transcript:

```text
-- Capture the ticket count before any requested changes for the final sanity check.

SELECT COUNT(*) AS tickets_before FROM tickets

\gset



-- Save existing ticket statuses so the final check can identify unintended changes.

CREATE TEMP TABLE ticket_status_before AS

SELECT id, status FROM tickets;

SELECT 40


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

 id | user_id |             title             |                      description                       | status | priority |         created_at
----+---------+-------------------------------+--------------------------------------------------------+--------+----------+-----------------------------
 43 |       1 | Follow-up on account settings | Please confirm the updated account settings are saved. | open   | medium   | 2026-11-24 12:19:30.6651+03
(1 row)

INSERT 0 1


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

 id |                title                |       created_at
----+-------------------------------------+------------------------
 28 | Payment method update failed        | 2026-06-19 16:31:00+03
 22 | API token permissions               | 2026-05-16 11:03:00+03
 32 | Cannot remove former employee       | 2026-03-02 15:08:00+03
 37 | Organization settings inaccessible  | 2026-02-04 12:03:00+03
 25 | Cannot sign in with SSO             | 2026-01-26 13:22:00+03
 13 | Account locked after login attempts | 2026-01-15 21:06:00+03
  1 | Cannot reset account password       | 2026-01-08 12:14:00+03
(7 rows)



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

 id | user_id |          title           |                         description                         | status | priority |       created_at
----+---------+--------------------------+-------------------------------------------------------------+--------+----------+------------------------
 40 |       7 | Close inactive workspace | Please close the unused workspace at the end of this month. | open   | low      | 2026-11-03 11:25:00+03
(1 row)



-- Requirement 3: resolve only the selected ticket and return its updated row.

UPDATE tickets

SET status = 'resolved'

WHERE id = :'ticket_to_resolve'

RETURNING *;

 id | user_id |          title           |                         description                         |  status  | priority |       created_at
----+---------+--------------------------+-------------------------------------------------------------+----------+----------+------------------------
 40 |       7 | Close inactive workspace | Please close the unused workspace at the end of this month. | resolved | low      | 2026-11-03 11:25:00+03
(1 row)

UPDATE 1


-- Requirement 3: show the selected ticket after the update.

SELECT *

FROM tickets

WHERE id = :'ticket_to_resolve';

 id | user_id |          title           |                         description                         |  status  | priority |       created_at
----+---------+--------------------------+-------------------------------------------------------------+----------+----------+------------------------
 40 |       7 | Close inactive workspace | Please close the unused workspace at the end of this month. | resolved | low      | 2026-11-03 11:25:00+03
(1 row)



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

 id | user_id |             title             |                          description                          | status | priority |       created_at
----+---------+-------------------------------+---------------------------------------------------------------+--------+----------+------------------------
  1 |       1 | Cannot reset account password | The password reset link expires immediately after it is sent. | open   | high     | 2026-01-08 12:14:00+03
(1 row)



-- Requirement 4: confirm the selected ticket has no history rows before deletion.

SELECT COUNT(*) AS history_rows_before_delete

FROM ticket_history

WHERE ticket_id = :'ticket_to_delete';

 history_rows_before_delete
----------------------------
                          0
(1 row)



-- Requirement 4: delete only the selected ticket and return the deleted row.

DELETE FROM tickets

WHERE id = :'ticket_to_delete'

RETURNING *;

 id | user_id |             title             |                          description                          | status | priority |       created_at
----+---------+-------------------------------+---------------------------------------------------------------+--------+----------+------------------------
  1 |       1 | Cannot reset account password | The password reset link expires immediately after it is sent. | open   | high     | 2026-01-08 12:14:00+03
(1 row)

DELETE 1


-- Requirement 4: confirm the deleted ticket no longer exists.

SELECT *

FROM tickets

WHERE id = :'ticket_to_delete';

 id | user_id | title | description | status | priority | created_at
----+---------+-------+-------------+--------+----------+------------
(0 rows)



-- Capture the ticket count after the delete for the final sanity check.

SELECT COUNT(*) AS tickets_after_delete FROM tickets

\gset



-- Requirement 5(a): show each ticket with its user's name using an inner join.

SELECT t.title, t.status, u.name AS user_name

FROM tickets AS t

INNER JOIN users AS u ON u.id = t.user_id

ORDER BY t.id;

                title                |   status    |   user_name
-------------------------------------+-------------+----------------
 Invoice shows duplicate charge      | in_progress | Maya Chen
 Update billing address              | resolved    | Maya Chen
 Export report is incomplete         | open        | Maya Chen
 Two-factor code not accepted        | in_progress | Maya Chen
 Notification preferences            | resolved    | Maya Chen
 Mobile app freezes on launch        | in_progress | Liam Patel
 Unable to attach a PDF              | open        | Liam Patel
 Team invite not received            | resolved    | Liam Patel
 Search results are outdated         | open        | Liam Patel
 Subscription cancellation           | resolved    | Liam Patel
 Dashboard loading slowly            | in_progress | Liam Patel
 Account locked after login attempts | open        | Sofia Garcia
 Receipt needed for last payment     | resolved    | Sofia Garcia
 Cannot change profile picture       | in_progress | Sofia Garcia
 Incorrect time zone in calendar     | open        | Sofia Garcia
 Archived project disappeared        | resolved    | Sofia Garcia
 Accessibility keyboard navigation   | in_progress | Sofia Garcia
 Webhook delivery failures           | in_progress | Noah Williams
 Change organization owner           | open        | Noah Williams
 Usage total differs from report     | resolved    | Noah Williams
 API token permissions               | open        | Noah Williams
 Add a second billing contact        | resolved    | Noah Williams
 Bulk import rejected rows           | in_progress | Noah Williams
 Cannot sign in with SSO             | open        | Ava Thompson
 Missing activity history            | resolved    | Ava Thompson
 Keyboard shortcut conflict          | in_progress | Ava Thompson
 Payment method update failed        | open        | Ava Thompson
 Team member cannot access files     | resolved    | Ava Thompson
 Report date filter                  | in_progress | Ava Thompson
 Email verification link expired     | resolved    | Ethan Kim
 Cannot remove former employee       | open        | Ethan Kim
 Custom fields not saved             | in_progress | Ethan Kim
 Weekly digest arrives twice         | open        | Ethan Kim
 Restore deleted comment             | resolved    | Ethan Kim
 Slow file preview                   | in_progress | Ethan Kim
 Organization settings inaccessible  | open        | Isabella Brown
 Tax amount on invoice               | resolved    | Isabella Brown
 Import contacts from spreadsheet    | in_progress | Isabella Brown
 Close inactive workspace            | resolved    | Isabella Brown
 Follow-up on account settings       | open        | Maya Chen
(40 rows)



-- Requirement 5(b): list every user and ticket count, including users with none.

SELECT u.id, u.name, COUNT(t.id) AS ticket_count

FROM users AS u

LEFT JOIN tickets AS t ON t.user_id = u.id

GROUP BY u.id, u.name

ORDER BY u.id;

 id |      name      | ticket_count
----+----------------+--------------
  1 | Maya Chen      |            6
  2 | Liam Patel     |            6
  3 | Sofia Garcia   |            6
  4 | Noah Williams  |            6
  5 | Ava Thompson   |            6
  6 | Ethan Kim      |            6
  7 | Isabella Brown |            4
  8 | Lucas Martin   |            0
(8 rows)



-- Requirement 6(a): count tickets by status, most common status first.

SELECT status, COUNT(*) AS ticket_count

FROM tickets

GROUP BY status

ORDER BY ticket_count DESC, status;

   status    | ticket_count
-------------+--------------
 resolved    |           14
 in_progress |           13
 open        |           13
(3 rows)



-- Requirement 6(b): count tickets per user, most tickets first.

SELECT u.id, u.name, COUNT(t.id) AS ticket_count

FROM users AS u

LEFT JOIN tickets AS t ON t.user_id = u.id

GROUP BY u.id, u.name

ORDER BY ticket_count DESC, u.id;

 id |      name      | ticket_count
----+----------------+--------------
  1 | Maya Chen      |            6
  2 | Liam Patel     |            6
  3 | Sofia Garcia   |            6
  4 | Noah Williams  |            6
  5 | Ava Thompson   |            6
  6 | Ethan Kim      |            6
  7 | Isabella Brown |            4
  8 | Lucas Martin   |            0
(8 rows)



-- Requirement 7, page 1: show the newest ten tickets in deterministic order.

SELECT id, title, created_at

FROM tickets

ORDER BY created_at DESC, id DESC

LIMIT 10 OFFSET 0;

 id |               title               |         created_at
----+-----------------------------------+-----------------------------
 43 | Follow-up on account settings     | 2026-11-24 12:19:30.6651+03
 40 | Close inactive workspace          | 2026-11-03 11:25:00+03
 36 | Slow file preview                 | 2026-10-22 09:16:00+03
 30 | Report date filter                | 2026-10-12 19:27:00+03
 24 | Bulk import rejected rows         | 2026-10-01 15:44:00+03
 18 | Accessibility keyboard navigation | 2026-09-18 13:29:00+03
 35 | Restore deleted comment           | 2026-09-05 17:41:00+03
 29 | Team member cannot access files   | 2026-08-27 12:46:00+03
 12 | Dashboard loading slowly          | 2026-08-09 12:37:00+03
  6 | Notification preferences          | 2026-07-21 16:18:00+03
(10 rows)



-- Requirement 7, page 2: show the next ten tickets in deterministic order.

SELECT id, title, created_at

FROM tickets

ORDER BY created_at DESC, id DESC

LIMIT 10 OFFSET 10;

 id |              title               |       created_at
----+----------------------------------+------------------------
 39 | Import contacts from spreadsheet | 2026-07-15 14:39:00+03
 23 | Add a second billing contact     | 2026-07-07 18:58:00+03
 34 | Weekly digest arrives twice      | 2026-06-28 13:53:00+03
 28 | Payment method update failed     | 2026-06-19 16:31:00+03
 11 | Subscription cancellation        | 2026-06-14 17:02:00+03
 17 | Archived project disappeared     | 2026-06-02 19:15:00+03
 22 | API token permissions            | 2026-05-16 11:03:00+03
  5 | Two-factor code not accepted     | 2026-05-04 20:26:00+03
 38 | Tax amount on invoice            | 2026-04-30 18:12:00+03
 16 | Incorrect time zone in calendar  | 2026-04-25 10:42:00+03
(10 rows)



-- Requirement 7, page 3: show the next ten tickets in deterministic order.

SELECT id, title, created_at

FROM tickets

ORDER BY created_at DESC, id DESC

LIMIT 10 OFFSET 20;

 id |              title              |       created_at
----+---------------------------------+------------------------
 33 | Custom fields not saved         | 2026-04-17 21:19:00+03
 27 | Keyboard shortcut conflict      | 2026-04-08 11:57:00+03
 10 | Search results are outdated     | 2026-04-02 13:11:00+03
 21 | Usage total differs from report | 2026-03-28 14:17:00+03
  4 | Export report is incomplete     | 2026-03-19 11:40:00+03
 15 | Cannot change profile picture   | 2026-03-11 16:24:00+03
 32 | Cannot remove former employee   | 2026-03-02 15:08:00+03
 26 | Missing activity history        | 2026-02-22 20:09:00+03
  9 | Team invite not received        | 2026-02-17 19:43:00+03
 20 | Change organization owner       | 2026-02-12 17:36:00+03
(10 rows)



-- Requirement 8: show counts before and after each row-count change.

SELECT :'tickets_before'::integer AS tickets_before,

       :'tickets_after_insert'::integer AS tickets_after_insert,

       :'tickets_after_insert'::integer - :'tickets_before'::integer AS insert_delta,

       :'tickets_after_delete'::integer AS tickets_after_delete,

       :'tickets_after_delete'::integer - :'tickets_after_insert'::integer AS delete_delta,

       :'tickets_after_delete'::integer - :'tickets_before'::integer AS net_delta,

       (:'tickets_after_insert'::integer - :'tickets_before'::integer = 1) AS insert_was_plus_one,

       (:'tickets_after_delete'::integer - :'tickets_after_insert'::integer = -1) AS delete_was_minus_one;

 tickets_before | tickets_after_insert | insert_delta | tickets_after_delete | delete_delta | net_delta | insert_was_plus_one | delete_was_minus_one
----------------+----------------------+--------------+----------------------+--------------+-----------+---------------------+----------------------
             40 |                   41 |            1 |                   40 |           -1 |         0 | t                   | t
(1 row)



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

 preexisting_tickets_with_status_changes | changed_ticket_ids | intended_ticket_resolved
-----------------------------------------+--------------------+--------------------------
                                       1 | 40                 |                        1
(1 row)

```
