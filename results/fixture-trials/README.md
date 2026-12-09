# Fixture generation and loading

We tested three questions using the Rails 8.1 and PostgreSQL 17 lab at
`2b93aa1`. All measurements use synthetic records.

## Reproduce

From a checkout with the lab bundle installed, run:

```sh
COMPOSE_PROJECT_NAME=bikes-fixture-trials flock /tmp/bike-trials-timing.lock bin/lab bin/fixture-trials
```

The runner prepares slots 71 and 72. It creates random worker databases for the
rebuild and generation trials and drops them after each probe. It uses
disposable schemas for the other cases. Pass `generation`, `reuse`,
`selective` or `startup` after `bin/fixture-trials` to run one part.
[Raw measurements](run.jsonl) contain all three paired rounds in rotating
order. Times below are medians on one local machine. SQL counts cover Active
Record events, including schema queries and transaction commands. For clean
rebuilds, add two administrative commands sent through the separate PostgreSQL
connection.

## Can reviewers trust the diff?

The exporter produced identical names and bytes for all twelve committed files
in two fresh databases. We changed the clock by a year, set different random
seeds and advanced the surrounding rider sequences to 7100 and 7200. The exporter
creates new sequences inside its own schema. The checkout contains no wall-clock
timestamp or randomly generated application value.

The runner validates the [synthetic insurer response](../../shared/experiments/fixtures/approval.json)
against the existing OpenAPI approval schema and checks that WebMock serves those
bytes to the actual checkout. The proposed pricing rule adds a 300-cent fee for an insured rental.
Four files change. The two-day charge, payment and quote total rise from 3600
to 3900 cents. The original quote line keeps the 3600-cent base price and a
new line records the fee. The uninsured office checkout keeps its original price.
[Reviewed rows](revised.yml) pin the revised output. The exporter's built-in
check rejected a stale charge, a missing payments file and an obsolete fixture.
The runner makes those changes in a temporary copy.

Across three rounds, checking both the weekend and office scenarios took 308 ms and 402 SQL events. Checking the affected weekend alone took 179 ms and 201 events.

The affected-only check assumes the fee change touches the weekend rental.
When we deliberately removed the office invoice fixture, the weekend-only check
passed. Regenerating and checking the office case caught it. This experiment
supplies the scenario mapping by hand.

## Reuse or rebuild?

Each trial starts with the same tracked rider rows, one fixture-owned hotel
account, and one independent account. Switching branches removes the hotel
fixture. A tracked reload compares row versions and reloads the retained
riders. A clean rebuild disconnects, drops the worker database, recreates it,
loads all 25 application tables and loads the new inventory. Timings include
the branch switch itself. Creating the initial inventory, warming PostgreSQL
and producing the YAML happen before timing.

| Riders | Clean ms | Tracked ms | Clean SQL events | Tracked SQL events |
| ---: | ---: | ---: | ---: | ---: |
| 100 | 872 | 48 | 161 | 26 |
| 500 | 893 | 67 | 161 | 26 |
| 1000 | 906 | 95 | 161 | 26 |
| 5000 | 1068 | 279 | 161 | 26 |

Each tracked reload retained just the independent account. Each rebuild started
with zero accounts. Both paths loaded the specified rider count. Only riders
and accounts carry data in this benchmark. The cost of reloading many populated
tables may differ.

## What should each test load?

We built 100 rental graphs around one shared location (1101 rows). One test
group requires rentals 1 and 2. The other needs 2 and 3. A selected inventory
has 23 rows. Both groups check the real rental business rules and the policy
reference for each required rental. We load all 12 fixture tables in every mode.

With Rails already running, loading the first file took 243 ms for all rows and 146 ms for a subset. Switching to the second file then took 212 ms and 130 ms, respectively.

| Worker configuration | Full setup ms | Subset setup ms | Full ready ms | Subset ready ms |
| --- | ---: | ---: | ---: | ---: |
| 1 worker, slot 71 | 276 | 217 | 1521 | 1421 |
| 2 workers, slot 71 | 307 | 247 | 1527 | 1466 |
| 2 workers, slot 72 | 305 | 242 | 1517 | 1465 |

Sequential setup in one schema exposed a correctness issue. The second subset
kept rental 2 and replaced rental 1 with rental 3. Running a temporary load for
the other group inside a transaction restored the earlier subset on rollback.
Two concurrent processes also passed when each loaded its own database. Use a
complete subset per worker or restore it between files when tests share a
database.

Worker startup measures elapsed time from process launch through Rails boot,
connection setup and fixture loading. The database schema and YAML already
exist. Each worker records its own readiness time before its business checks.
These timings exclude container startup, Rails test discovery and test bodies.
