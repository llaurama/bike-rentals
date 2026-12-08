# Bike shop test data comparison

Four Rails API apps serve the same rental desk. Jo rents bike T-7 for two days
at $18 per day. The shop must keep the original $36 charge when rates change.
A second rider must wait until Jo returns the bike.

Each folder boots its own Rails application with separate SQLite files.
Keep the folders together. They link to the same [models and services](shared/app),
[schema](shared/db/schema.rb) and [tests](shared/test/contract.rb).
The root lockfile pins Rails, SQLite, Minitest, Mocha and Puma for all four.

| App | How a test gets Jo's open rental |
| --- | --- |
| [manual](manual/test/fixtures) | Rails loads four handwritten YAML rows linked by labels. |
| [direct](direct/test/setup_rental.rb) | The test writes four records with a fixed charge. |
| [service](shared/test/build_checkout.rb) | The test creates a rider and bike and calls Checkout to set the charge. |
| [generated](generated/generate.rb) | The generator runs the service recipe in an empty in-memory database. Rails loads the saved YAML in tests. |

## Run the comparison

Run these commands from the repository root with Docker on Linux.
The wrapper keeps gems in the ignored vendor directory. On a fresh checkout,
install them once. If the Docker bridge cannot resolve RubyGems, prefix the
install command with SHOP_NETWORK=host on Linux.

```sh
bin/ruby-env bundle install --jobs 4
bin/ruby-env bin/verify
bin/ruby-env bin/check-regression
bin/ruby-env bin/compare
bin/ruby-env bin/count-sql
```

With Ruby 3.4 and Bundler installed locally, omit the bin/ruby-env prefix.
The regression check uses GNU sed and tar.

- **verify** rebuilds the generated rows in memory, checks for drift and runs
  seven tests per app. Mocha forces a charge failure to test rollback.
- **check-regression** copies the source into a temporary directory and changes
  the receipt to use today's rate. Each suite must catch $44 in place of $36.
- **compare** runs 100 independent receipt requests per app with one fresh
  Rails process per batch. It warms each app once, rotates the order over five
  rounds and prints seconds for Minitest and the full process. It checks the
  test and assertion counts. It excludes Docker startup, fixture generation
  and dependency installation. Run verify first to prepare all databases.
- **count-sql** runs the workload separately. It counts uncached SQL statements
  after the test helper loads, including batched fixture writes. The simple
  statement splitter assumes this dataset has no semicolons in values.

## Try one app

```sh
bin/ruby-env bin/demo service
bin/ruby-env sh -c 'cd service && bin/rails test'
```

Replace service with manual, direct or generated. The demo seeds development
data, checks out a bike and returns it through the Rails request stack.
Each run keeps the completed rental in that app's development database.
Tests use transactions in a separate test database.

The local demo has no authentication. Send numeric IDs and whole days from
1 through 14 as JSON to POST /rentals. GET /rentals/:id reads the receipt.
POST /rentals/:id/close records a return. The schema enforces one open rental
per bike and one charge per rental. Checkout stores integer cents and rolls
back both writes together.

## Refresh generated data

After an intentional change, review the expected price in the generator and
the shared tests. Regenerate the files and inspect the diff.

```sh
bin/ruby-env sh -c 'cd generated && bin/rails runner -e test generate.rb'
git diff -- generated/test/fixtures
bin/ruby-env bin/verify
```

The drift check covers the four exported rows. Extend the export and tests
if a new business rule requires another related record.

## Local results

Ruby 3.4.10, Rails 8.1.4.1, SQLite adapter 2.10.2, Minitest 5.27.0 and
Mocha 2.8.2 ran inside one Linux container. Each cell shows the median and
range across five rounds in milliseconds for 100 requests.

| Setup | Suite | Full Rails process | Inserts in a separate run |
| --- | ---: | ---: | ---: |
| Manual YAML | 219 (209 to 222) | 707 (693 to 720) | 4 |
| Direct records | 310 (301 to 317) | 790 (778 to 805) | 400 |
| Checkout service | 308 (288 to 322) | 794 (767 to 815) | 400 |
| Generated YAML | 221 (214 to 223) | 728 (716 to 735) | 4 |

Both fixture apps loaded four rows once. Each per-test builder wrote four
rows for every request. The fixture apps also ran one more SELECT per test.
The separate SQL counts show how the work differs. They cannot tell us how
much time each statement took. Process startup and shutdown account for
roughly half a second per batch.

The two fixture strategies overlap in suite time. So do the two builders.
This small checkout runs entirely in SQLite. Results do not predict the
cost of a service that calls vendors, schedules jobs or builds a larger graph.

See the [individual rounds](results/runs.csv), [summary](results/summary.csv)
and [SQL counts](results/sql.txt).
