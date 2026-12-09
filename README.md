# Bike rentals after eight releases

The shop started with walk-ins. It now takes online and hotel reservations,
runs several branches, bills companies, insures bikes and reconciles payments.
All data is synthetic. Use this local Rails API to see how test setup ages.

Six apps share [the business code](shared/app), [the schema](shared/db/schema.rb)
and [the same tests](shared/test/cases). Each app has its own PostgreSQL database.
The main example is Jo's two-day rental of T-7 at Harbor. The receipt must keep
the original $36 price after the shop raises its rate.

| App | How it prepares Jo's rental |
| --- | --- |
| [legacy](legacy/test/setup_rental.rb) | Six old fixtures and an inline charge. The receipt works, but the rental lacks a quote, checkout event, policy and payment. |
| [manual](manual/test/fixtures) | Twelve hand-written rows with named relationships. |
| [direct](direct/test/setup_rental.rb) | A Ruby helper writes twelve rows per test. |
| [service](shared/test/build_checkout.rb) | Reserve and FulfillReservation build the rental. WebMock supplies the insurer response. |
| [generated](generated/generate.rb) | The same services write to a temporary PostgreSQL schema. Rails loads the exported YAML in tests. |
| [hybrid](hybrid/test/trial_setup.rb) | Saved receipts, in-memory validation inputs, bulk report rows and fresh checkout through real services. |

Read the [experiment report](results/backlog-experiments.md) for findings across the full backlog.
See the [typed pickup orchestrator trial](results/typed-pickup/README.md) for a controller and an automated caller that share a write operation.
The [typed result trial](results/data-result/README.md) follows success and rejection through those same callers.
The [nested transaction trial](results/cascade/README.md) follows child failures through a fresh API read and a Rails error reporter.
Start with the [results and tradeoffs](results/brownfield/README.md).
Read the [maintenance experiment](results/maintenance/README.md) for the cost of six successive changes. Run it with `bin/lab bin/maintenance`.
See [what happens when a fixture file disappears](results/ownership/README.md). Run it with `bin/lab bin/ownership`.
The original SQLite comparison remains at commit `fc600e3`. The files directly
under [results](results) belong to that earlier experiment.

## Run locally

Use Docker with Compose on Linux. Run these commands from the project root.
The Ruby 3.4 wrapper installs gems under vendor. The lab wrapper starts
PostgreSQL 17 and Redis 7 on a private Compose network. It publishes no ports.

```sh
bin/ruby-env bundle install --jobs 4
bin/lab bin/prepare
bin/lab bin/verify
bin/lab bin/demo service
```

On Linux, if the Docker bridge cannot resolve RubyGems, use
`SHOP_NETWORK=host bin/ruby-env bundle install --jobs 4` for installation.
The demo runs a walk-in checkout and return through Rails and keeps that history
in development. The test seeds never add development records. To stop the
services without removing their storage, run `docker compose stop`.

## Follow one change

1. Run `bin/lab bin/history`. Each migration runs against the rows left by the
   earlier releases. The script checks the original charge after every step.
   It rolls back the whole temporary schema. The eight commits record schema
   changes and example data. They do not recreate eight independent app binaries.
2. Run `bin/lab bin/changes`. Read the JSON lines for the deposit, itemized tax,
   old corporate authorization, insurer response and missing payment experiments.
   Each uses a fresh copy of the original source. The probe compares the prepared
   rental with fresh individual and corporate checkouts.
3. Run `bin/lab bin/check-regression`. Every app must fail the receipt test
   for exactly the wrong price in a temporary source copy.
4. Review [the rules](shared/test/rental_rules.rb) and [their negative tests](shared/test/cases/audit_test.rb).
   They apply to active current reservations. Walk-ins from the first release
   predate these guarantees. The legacy test asserts the exact known gaps.
5. To update generated data after a deliberate change, run
   `bin/lab sh -c 'cd generated && bin/rails runner -e test generate.rb'`.
   Review `git diff -- generated/test/fixtures` and run verify again.
   The default verification rejects stale, missing and extra fixture files.

## Repeat the experiments

| Command | What it measures |
| --- | --- |
| `bin/lab bin/compare` | One warmup per app, then five rotating rounds of 100 receipt tests. Minitest and whole-process times exclude Docker startup and generation. |
| `bin/lab bin/count-sql` | Separate SQL counts for that workload. The counter splits simple SQL batches on semicolons and excludes schema, cached and transaction events. |
| `bin/lab bin/refresh-cost` | Five fresh processes rebuild the snapshot and compare it with the saved files. |
| `bin/lab bin/setup-cost` | Nonblank lines in each setup, including generated data. This is a size measure. It cannot tell us how long a developer takes to maintain the code. |
| `bin/lab bin/reuse` | One checkout per test, class or process. Four classes each run 25 tests that change the rate and return the bike. The runner rolls back each test and checks for leaks. |
| `bin/lab bin/schedule` | Service suite under Rails parallelization, serial execution, round-robin files, files weighted by this run's serial timings and a shared Redis queue. |
| `bin/lab env SEED=947 LAB_WORKERS=2 bin/verify` | Run all six suites with another order and two Rails worker processes. |

Run one experiment at a time. Most commands use slot 0. Scheduling uses
slots 11 and 12, and reuse uses 15. Do not share slots across concurrent runs.
The queue hands out whole files to two local processes. Each has its own
database. The runner rejects missing or repeated files and checks test counts.
It fails the run if a worker dies. It has no worker recovery protocol.

The insurance endpoint uses a reserved test domain. WebMock and synthetic VCR
recordings keep tests offline. Sidekiq uses its in-process test queue, and the
payment tests drain it. Flipper uses memory. The two providers simulate
different payment references. The lab has no authentication or real accounts.

For a separate service profile and coverage report, run

```sh
bin/lab sh -c 'cd service && TEST_PROF=1 EVENT_PROF=sql.active_record COVERAGE=1 bin/rails test --seed 831'
```

Open service/coverage/index.html after the run. Profile and time the suite
separately because instrumentation changes its runtime.
