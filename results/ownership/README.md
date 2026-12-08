# When a fixture file disappears

We can delete the file and reuse the test database. The loader needs a record
of what it loaded last time. Without that record, it cannot tell who owns an
old row.

Run `bin/lab bin/ownership` from the project root after the usual lab setup.
The [runner](../../shared/ownership/run.rb) uses slot 61 in the generated app.
It loads both hand-written and generated YAML through Rails. Each case gets
a separate PostgreSQL schema. The runner drops it at the end. It copies
fixtures to temporary directories and leaves the source files alone.

## What happened

Both sets gave the same results. We simulated switching branches by changing
the complete fixture directory. Harbor stopped requiring insurance. We removed
`policies.yml` and kept the rental.

| Case | Result |
| --- | --- |
| Plain Rails | Jo still had policy POL-7 at the uninsured shop. |
| Delete every row in a retired table | Removing the hotel fixture also erased an independent company. |
| Track rows, switch to uninsured, reload, then switch back | POL-7 disappeared, stayed gone and returned. The rental passed the business checks at each step. |
| Remove the hotel fixture with another company present | Only the hotel disappeared. The other company's ID and name survived. |
| Load the hotel file while the independent company exists | The loader stopped, both when the file stayed and when it came back. Rails would replace the whole table. |
| Replace a policy with an identical copy under the same ID | The loader detected the new row and stopped. |
| Leave a claim against the policy | PostgreSQL blocked deletion. All application rows and ownership records stayed intact. |
| Break the bike price check after retiring the policy | The transaction restored the policy, the other rows and the ownership records. |
| Reject a rider entry during the history rewrite | The old history and application rows returned together. |
| Start tracking after a plain Rails load | The loader refused to take ownership of existing rows. |

## What it costs

The [loader](../../shared/ownership/loader.rb) stores each fixture's table, ID
and PostgreSQL row version (`xmin`) in the same schema. A fresh database
connection can read that history. Each load removes unchanged rows
from retired tables, checks and reloads active tables, then replaces the
history in one transaction.
PostgreSQL sequence changes can survive a rollback. The checks compare rows.

Start with empty fixture tables. Use one writer and one full inventory per
schema. A single test's selection cannot tell you which files were deleted.
The lab uses flat YAML files, numeric IDs and one table per file. It tests
one retired table at a time. Removing related tables together would require
deleting children first. PostgreSQL can reuse transaction IDs, so treat
`xmin` as a short-lived check in a disposable database.

I'd use a fresh database for a disposable CI worker. For local reuse, weigh
the extra reads and writes against the cost of starting clean. This experiment
checks correctness. It does not measure speed or change the normal test loader.
