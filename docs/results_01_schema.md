# Support tickets database verification

Database: `support_tickets_db` on `localhost:5432`

Schema and seed scripts: `sql/01_schema.sql`, then `sql/02_seed.sql`
Both scripts executed successfully.

## Tables (`\dt`)

```text
             List of relations
 Schema |      Name      | Type  |  Owner
--------+----------------+-------+----------
 public | ticket_history | table | postgres
 public | tickets        | table | postgres
 public | users          | table | postgres
(3 rows)
```

## Tickets table (`\d tickets`)

```text
                                    Table "public.tickets"
   Column    |           Type           | Collation | Nullable |           Default
-------------+--------------------------+-----------+----------+------------------------------
 id          | integer                  |           | not null | generated always as identity
 user_id     | integer                  |           | not null |
 title       | text                     |           | not null |
 description | text                     |           | not null |
 status      | text                     |           | not null | 'open'::text
 priority    | text                     |           | not null | 'medium'::text
 created_at  | timestamp with time zone |           | not null | now()
Indexes:
    "tickets_pkey" PRIMARY KEY, btree (id)
Check constraints:
    "tickets_priority_check" CHECK (priority = ANY (ARRAY['low'::text, 'medium'::text, 'high'::text]))
    "tickets_status_check" CHECK (status = ANY (ARRAY['open'::text, 'in_progress'::text, 'resolved'::text]))
Foreign-key constraints:
    "tickets_user_id_fkey" FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT
Referenced by:
    TABLE "ticket_history" CONSTRAINT "ticket_history_ticket_id_fkey" FOREIGN KEY (ticket_id) REFERENCES tickets(id) ON DELETE CASCADE
```

## Row counts

```text
   table_name   | row_count
----------------+-----------
 ticket_history |        16
 tickets        |        40
 users          |         8
(3 rows)
```

## Constraint checks

Each statement was run in its own `psql` invocation with `ON_ERROR_STOP=1`.

### (a) Insert a ticket with a nonexistent `user_id`

Statement:

```sql
INSERT INTO tickets (user_id, title, description) VALUES (999, 'Constraint test', 'Foreign key check');
```

Actual PostgreSQL output:

```text
ERROR:  insert or update on table "tickets" violates foreign key constraint "tickets_user_id_fkey"
DETAIL:  Key (user_id)=(999) is not present in table "users".
```

### (b) Insert a ticket with an invalid status

Statement:

```sql
INSERT INTO tickets (user_id, title, description, status) VALUES (1, 'Constraint test', 'Status check', 'invalid');
```

Actual PostgreSQL output:

```text
ERROR:  new row for relation "tickets" violates check constraint "tickets_status_check"
DETAIL:  Failing row contains (42, 1, Constraint test, Status check, invalid, medium, 2026-11-24 12:16:16.550058+03).
```

### (c) Delete a user who has tickets

Statement:

```sql
DELETE FROM users WHERE id = 1;
```

Actual PostgreSQL output:

```text
ERROR:  update or delete on table "users" violates foreign key constraint "tickets_user_id_fkey" on table "tickets"
DETAIL:  Key (id)=(1) is still referenced from table "tickets".
```
