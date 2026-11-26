# Support Tickets Database

A PostgreSQL 16 database for a small support ticket system. It stores users, their tickets, and status history. The `sql/` directory contains the schema, predictable sample data, query examples, transaction demonstrations, and an index evaluation.

## Requirements

- PostgreSQL 16 running on `localhost:5432`
- `psql` at `C:\Program Files\PostgreSQL\16\bin\psql.exe`
- PowerShell on Windows

## Running the SQL files

The database is named `support_tickets_db`. The runner creates it if it does not exist, prompts for the `postgres` password if `PGPASSWORD` is not already set, then runs the scripts in order:

```powershell
.\run_all.ps1
```

The same order can be run manually after creating the database and setting `PGPASSWORD` in the current PowerShell session:

```powershell
$psql = 'C:\Program Files\PostgreSQL\16\bin\psql.exe'
& $psql -h localhost -p 5432 -U postgres -d support_tickets_db -f sql\01_schema.sql
& $psql -h localhost -p 5432 -U postgres -d support_tickets_db -f sql\02_seed.sql
& $psql -h localhost -p 5432 -U postgres -d support_tickets_db -f sql\03_queries.sql
& $psql -h localhost -p 5432 -U postgres -d support_tickets_db -f sql\04_transaction.sql
& $psql -h localhost -p 5432 -U postgres -d support_tickets_db -f sql\05_index.sql
```

`01_schema.sql` drops and recreates the three application tables, so running the full sequence resets the database's application data. `03_queries.sql` performs an insert, update, and delete. `04_transaction.sql` intentionally tests rollback behavior. `05_index.sql` replaces its previous synthetic performance-test rows with 200,000 rows before comparing plans and creating an index, so it can be rerun without accumulating test rows. The transaction script intentionally produces a CHECK-constraint error and then rolls back, so it must run without `ON_ERROR_STOP`.

Captured PostgreSQL results are in [docs/results_01_schema.md](docs/results_01_schema.md), [docs/results_03_queries.md](docs/results_03_queries.md), [docs/results_04_transaction.md](docs/results_04_transaction.md), and [docs/results_05_index.md](docs/results_05_index.md).

## Entity relationship diagram

```mermaid
erDiagram
    USERS ||--o{ TICKETS : submits
    TICKETS ||--o{ TICKET_HISTORY : records

    USERS {
        INTEGER id PK
        TEXT name
        TEXT email
    }

    TICKETS {
        INTEGER id PK
        INTEGER user_id FK
        TEXT title
        TEXT description
        TEXT status
        TEXT priority
        TIMESTAMPTZ created_at
    }

    TICKET_HISTORY {
        INTEGER id PK
        INTEGER ticket_id FK
        TEXT new_status
        TIMESTAMPTZ changed_at
    }
```

## Design decisions

- `tickets.user_id` uses `ON DELETE RESTRICT` so a user with tickets cannot be removed accidentally and leave those tickets without an owner.
- `tickets.user_id` is `NOT NULL` because every ticket must belong to a user.
- Status and priority use `CHECK` constraints to reject values outside the supported sets at the database boundary, instead of allowing inconsistent free text.
- `ticket_history.ticket_id` uses `ON DELETE CASCADE` so history cannot outlive its ticket if that ticket is deleted.
- Identity columns generate primary keys; application code and examples should look up real IDs rather than assume a gap-free sequence.
