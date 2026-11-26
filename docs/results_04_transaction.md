# Transaction results

Database: `support_tickets_db` on `localhost:5432`

Script: `sql/04_transaction.sql`

The script selected tickets from the live data: ticket 2 (`in_progress`) for the committed transaction, ticket 4 (`open`) for the rollback transaction, and ticket 5 (`in_progress`) for the failed transaction. The invalid history status was intentional. `psql` continued after the error, and the transaction was rolled back.

## Transaction 1: committed update and history

Actual PostgreSQL output:

```text
 id |   status    |             title
----+-------------+--------------------------------
  2 | in_progress | Invoice shows duplicate charge
(1 row)

BEGIN
UPDATE 1
INSERT 0 1
 id |  status  | new_status |          changed_at
----+----------+------------+-------------------------------
  2 | resolved | resolved   | 2026-11-24 12:24:09.070467+03
(1 row)

COMMIT
 id |  status  | new_status |          changed_at
----+----------+------------+-------------------------------
  2 | resolved | resolved   | 2026-11-24 12:24:09.070467+03
(1 row)
```

## Transaction 2: both changes rolled back

Actual PostgreSQL output:

```text
 id | status |            title
----+--------+-----------------------------
  4 | open   | Export report is incomplete
(1 row)

BEGIN
UPDATE 1
INSERT 0 1
 id |  status  | new_status |          changed_at
----+----------+------------+-------------------------------
  4 | resolved | resolved   | 2026-11-24 12:24:09.076392+03
(1 row)

ROLLBACK
 id | status | history_rows_after_rollback | original_status | history_rows_before_rollback | status_unchanged | history_unchanged
----+--------+-----------------------------+-----------------+------------------------------+------------------+-------------------
  4 | open   |                           0 | open            |                            0 | t                | t
(1 row)
```

## Transaction 3: constraint failure and rollback

Actual PostgreSQL output:

```text
 id |   status    |            title
----+-------------+------------------------------
  5 | in_progress | Two-factor code not accepted
(1 row)

BEGIN
UPDATE 1
psql:sql/04_transaction.sql:143: ERROR:  new row for relation "ticket_history" violates check constraint "ticket_history_new_status_check"
DETAIL:  Failing row contains (19, 5, not_a_status, 2026-11-24 12:24:09.079615+03).
ROLLBACK
 id |   status    | history_rows_after_failure | original_status | history_rows_before_failure | status_unchanged | history_unchanged
----+-------------+----------------------------+-----------------+-----------------------------+------------------+-------------------
  5 | in_progress |                          0 | in_progress     |                           0 | t                | t
(1 row)
```
