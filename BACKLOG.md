# Experiment backlog

The lab already compares [five ways to prepare a rental](results/brownfield/README.md),
tracks [six business-rule changes](results/maintenance/README.md), and tests
[fixture removal in a reused database](results/ownership/README.md).

Read the [consolidated results](results/backlog-experiments.md) for the findings and reproduction commands.

## Insurance contract

- [x] **How much can a hand-written OpenAPI contract catch in plain Ruby?**
  In this repo, define an approved insurance response in OpenAPI YAML. Make
  `deductible_cents` required and nullable. Send checkout a positive amount,
  zero, an explicit JSON null, and a body with the field missing. Agree on what
  checkout should do with an unknown deductible before writing the assertions.
  Compare the current client, an explicit Ruby check, and YAML-based validation.
  Record which inputs each accepts and what happens to the rental in each case.
  See the [checkout results and reproduction command](results/insurance-contract/README.md).

## HTTP responses and contract changes

- [x] **Can CI spot a stale stub or recording?** Validate WebMock requests and
  responses and VCR interactions against the pinned YAML for the matching path,
  method and status. Report valid examples separately from documented cases a
  test actually exercises. Keep HTTP examples as JSON or cassettes. Generate
  database fixtures only for state checkout persists.
- [x] **Which upstream changes reach the consumer undetected?** Run a small
  insurance provider in this repo. Remove a required field, add an enum value,
  change an endpoint, and return a valid-looking but incorrect amount. Also
  simulate a timeout and an error response. Compare replay, a local fake,
  specification comparison, and calls to the running provider. Record which
  check fails first and what stays green. Try a consumer-driven contract if
  these checks miss a concrete consumer expectation.
- [x] **Would generated Ruby signatures catch an additional bug?** After the
  plain Ruby trial, generate an RBS signature from the same YAML where feasible.
  Remove a nil guard in a caller. Check whether Steep catches it before
  execution and record how much setup and upkeep it takes.

## Fixture generation and maintenance

- [x] **Can reviewers trust a generated fixture diff?** Generate from verified
  HTTP examples in two fresh databases. Vary clock, random seed, and sequence
  state. Compare file contents and names. Change one rule and check that CI
  flags stale, missing, and obsolete files. Commit the intended fixture change
  with the rule in the same PR. Measure the cost of checking all scenarios
  against checking only those affected by the change.
- [x] **When does reusing the test database pay off?** Time a clean rebuild
  against a reload with row ownership tracking at 100, 500, 1,000, and 5,000
  synthetic rows. Include a branch switch that removes a fixture. Measure setup
  time and SQL work per worker and confirm unrelated rows survive.
- [x] **Which fixtures does a test actually need?** Compare loading the full
  inventory with loading the scenarios used by a single test file. Include
  shared reference rows and two tests with overlapping rentals. Measure local
  startup and per-worker cost. Check that switching subsets preserves fixtures
  another test needs.
- [x] **What does a gradual migration cost?** Move one group of legacy tests
  at a time. Run old and migrated tests together after each step. Track files
  touched, setup removed, failures found, and effort per business-rule change.

## Suite design and execution

- [x] **Does mixed setup earn its complexity?** Add a sixth app to the existing
  comparison. Try saved rentals for receipts, in-memory objects for validations,
  bulk rows for reports, and real checkout for workflow tests. Apply the same
  rule changes and compare run time, regressions caught, and repair effort.
- [x] **How does scheduling behave at a larger scale?** Give static file groups,
  timing-based groups, and a shared work queue the same uneven workload. Scale
  toward 5,000–20,000 tests and 100 scenarios in steps. Vary worker count and
  measure elapsed time, the last worker's finish gap, and fixture setup time.
- [x] **Can we reproduce hidden test dependencies?** Run files alone, shuffled,
  repeatedly, and on parallel workers. Introduce a known leak in data or HTTP
  stubs. Check which run exposes it and capture the seed and file order needed
  to reproduce it locally.
