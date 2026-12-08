# What changed after eight releases

For this shop, I would keep the checkout service as the source for the
main rental and export its rows for receipt tests. Run the refresh check on
every change. Keep separate tests that call checkout directly. A saved
receipt can stay correct after checkout stops taking payments.

## How much work did setup add?

Jo's receipt costs $36 in all five apps. The legacy graph omits four records
that current online checkouts require. Its timings describe an incomplete
starting point.

Each row covers five runs of 100 requests on PostgreSQL 17, with the same
Ruby 3.4 container, Rails 8.1.4.1 and Minitest 5.27.0. We warmed each app once,
rotated the order and used one process per batch. Times show the median and
range in milliseconds. SQL counts come from a separate run.

| Setup | Test time | Process time | Inserts | Reads |
| --- | ---: | ---: | ---: | ---: |
| Legacy | 627 (535 to 654) | 1488 (1338 to 1543) | 106 | 600 |
| Manual | 604 (489 to 717) | 1452 (1379 to 1615) | 12 | 600 |
| Direct | 1142 (974 to 1177) | 1984 (1694 to 2022) | 1200 | 500 |
| Service | 1550 (1508 to 1651) | 2447 (2335 to 2500) | 1200 | 1200 |
| Generated | 606 (562 to 689) | 1488 (1410 to 1578) | 12 | 600 |

Manual and generated ranges overlap. The builders both inserted 12 rows per
test. The service checked availability, loaded associations and called the
stubbed insurer. It ran 700 more reads than the direct builder over the batch.
Counts cannot tell us how much time each operation took.

A separate fresh process to regenerate and compare the YAML took a median
826 ms across five checks (802 to 851 ms). It includes app startup, schema
creation, service execution, serialization and comparison. Paying that cost
once for just this batch puts generated setup close to the service batch in
total process time. More consumers can share the refresh check.

[Raw rounds](runs.csv) · [Summary](summary.csv) · [SQL](sql.txt) ·
[Refresh](refresh.csv) · [Setup file sizes](footprint.jsonl)

## Which defects got through?

The [controlled changes](changes.jsonl) apply one edit at a time. The probe
distinguishes the prepared rental, a new personal checkout and a new corporate
checkout. The refresh column only applies to the generated app.

| Change | What the experiment showed |
| --- | --- |
| $50 deposit | The service raised the authorization to $86. The saved and direct setups still used $36. Refresh flagged the difference. |
| Itemized price | A $33 base and $3 tax kept the total at $36. A total-only assertion missed the change. Refresh caught the new lines. |
| Old corporate billing | The fresh company checkout authorized a payment and missed its invoice. Refreshing the personal rental alone missed both defects. |
| Insurer response | Moving the reference under a new key broke all seven receipt tests in the service app. Generated receipts still passed, but refresh caught the stale stub. |
| Missing payment | The live checkout lost its authorization. Only the service setup reflected that loss. The generated refresh rejected the invalid graph. |

The [migration replay](history.csv) checks a historical receipt at every
version. It also exercises the original branch backfill, old records without
corporate accounts and rentals that predate payment records.

## What did isolation cost?

The [reuse check](reuse.txt) ran 100 mutating tests for each scope. An outer
transaction shared a checkout per class or worker. Each test reloaded the
record by ID inside its own rollback boundary. The experiment used one process
and four classes. It does not establish safety for tests that commit records,
use other connections or run background workers.

The [scheduling smoke test](schedule.jsonl) ran all 513 service tests once per
mode. Rails used two process workers. The other modes used one or two separate
Rails processes. We prepared their databases before timing. Rails worker setup
ran inside its timed command. Redis assigned files to fixed lists or one shared
queue. The timing split used the serial run for weights. A file already in
progress stayed on its worker. The host also ran other checks. One run cannot
establish a winner or predict CI wall time.

See [suite checks](checks.txt) and the [service SQL profile](profile.txt).
The legacy suite makes fewer assertions because uninsured returns have no
policy to inspect. All apps check the same business operations.
