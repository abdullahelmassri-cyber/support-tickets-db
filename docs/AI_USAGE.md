# AI usage

AI assistance was used to generate and refine the database work:

- The three-table schema and hand-written sample users, tickets, and history rows were drafted from the requested requirements.
- The filtering, joins, grouping, pagination, transaction demonstrations, and composite-index evaluation were generated as SQL examples.
- The README design explanation and this usage summary were drafted with AI assistance.

The scripts and reported behavior were checked against the running PostgreSQL 16 database using `psql`, rather than treating generated SQL or estimated behavior as verified:

- The schema and seed scripts were executed, then table definitions, table counts, and real constraint errors were captured.
- The query script was executed and its actual inserts, updates, deletes, joins, grouped counts, pages, and final sanity checks were recorded.
- Transaction output showed a successful `COMMIT` only after both operations, and true status/history checks after both rollback cases.
- Index plans were measured three times before and after creating the index on 200,000 synthetic performance-test tickets. The captured median changed from 46.613 ms before to 0.055 ms after; the results document includes every run and notes the first-run outlier and cache variability.

One concrete check mattered: failed inserts consumed identity sequence values, so the next successful ticket ID was not simply the previous maximum plus one. The transaction and query scripts select user and ticket IDs from the live tables rather than assuming IDs are contiguous. The update and delete examples also select the target row before changing it and constrain the mutation by that specific ID.

The index evaluation's 200,000 generated rows are explicitly labeled performance-test data, and the script removes earlier generated rows and drops its test index before rerunning. Its measured plans and index size are reported as captured, including run-to-run variability rather than presenting the median as a guaranteed production improvement.
