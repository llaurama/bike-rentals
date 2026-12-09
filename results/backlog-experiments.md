# Rails test suite experiments

These experiments use the synthetic bike rental app, a local PostgreSQL database
and a simulated insurer. The first insurance trial introduced a rule for approved
coverage. The insurer must send a deductible. The amount may be null.

## Insurance responses

| Question | What the experiment showed |
| --- | --- |
| Can YAML validate nullable data in plain Ruby? | Yes. The existing checkout booked all six responses. Explicit Ruby validation and the OpenAPI schema both accepted a positive amount, zero and null. Both rejected a missing, negative or string amount before checkout wrote any records. [Checkout trials](insurance-contract/README.md) |
| Will passing tests reveal a stale recording or stub? | A passing service setup used an approval without the required deductible or JSON content type. A strict check failed. Adding the content type and sending an explicit null passed. The auditor also flagged a deliberately incompatible VCR recording used to test failure. [Recording audit](http-trials/README.md) |
| Which provider changes escape replay? | The fixed fake and recording stayed green through six upstream changes. A live response and a pinned contract exposed a removed field and a new currency. A live call exposed the moved route, timeout and 503. Only the known-booking assertion caught a plausible increase from 5000 to 7500 cents. [Provider matrix](http-trials/provider.jsonl) |
| What did a generated signature add? | Steep flagged one nil receiver when the caller lost its guard. This used one typed accessor generated from the YAML, a small caller signature and an isolated development dependency. The input parser still needs runtime validation. [Signature experiment](http-trials/README.md) |

## Recommended fixture workflow for this app

Commit generated fixture changes in the same pull request as the business rule
that caused them. Reviewers can then see which saved records the rule changes.
In CI, regenerate every scenario and compare it with the committed files. The
targeted check missed a deleted office invoice. [Freshness trial](fixture-trials/README.md)

For each checkout rule that creates saved state, keep a test that starts a
fresh booking, runs checkout and asserts the outcome of that rule. In the
one-cent pricing trial, the saved receipt still passed. The workflow test
caught the incorrect charge. [Migration trial](migration-trials/README.md)

## Fixture and migration results

The exporter reproduced all 12 fixture files byte for byte across two fresh
databases. A $3 insurance fee changed four files covering the charge, payment, quote lines and quote total.
A full check caught stale, missing and obsolete fixtures. Checking only the
weekend rental took 179 ms against 308 ms for both scenarios, but it missed
a deliberately removed office invoice. [Generation trials](fixture-trials/README.md)

On a reused worker, tracking owned rows beat a clean database rebuild at all
four tested sizes. At 5,000 riders the median was 0.28 s for a tracked reload
and 1.07 s for a rebuild. Reloading preserved an independent account when
the hotel fixture disappeared. The full rebuild discarded both. These trials
concentrate rows in one table. [Reuse measurements](fixture-trials/run.jsonl)

Selecting two rental graphs around a shared location reduced the inventory from
1,101 to 23 rows. Median fresh-worker readiness moved from 1.52 s to 1.42 s.
Switching subsets in a shared schema removed a rental that the previous file
needed. Loading the temporary subset inside a transaction and rolling it back
restored the original rows. Separate worker databases also passed.
[Selective loading](fixture-trials/README.md)

During a gradual migration, the first two groups moved to cheaper setup while a
one-cent checkout regression still passed. Moving the workflow group to a fresh
checkout caught it. Moving receipts to shared saved fixtures touched 14 paths,
including generated data. [Migration steps](migration-trials/README.md)

In the mixed app, a fresh workflow caught the price regression and the saved
receipt kept its old value. When a real booking fee increased by $2, the
service-backed workflow picked it up immediately. The saved receipt needed the
four regenerated files shared by both fixture consumers. A change to late fees
needed only the new expectation because the test actually returned the bike.
For 60 tests divided evenly among four groups, median wall time was 2.27 s
with mixed setup, 2.77 s with service setup and 2.11 s with generated fixtures. [Six-app comparison](migration-trials/README.md)

## Scheduling and isolation

Across 20,000 synthetic receipt tests and four workers, the median elapsed times
were 3.71 s for static file groups, 1.89 s for a split based on measured file
durations and 1.97 s for a shared queue. We deliberately put long files in the
same static group. Timing weights came from one serial pass over the same files.
The trial supports balancing uneven work. It gives little reason to prefer a
queue over accurate timings on this workload. [Scale trial](suite-scale/README.md)

A rider left behind by a test broke the next file on seeds 2, 3 and 4. Both files
passed alone and when assigned separate workers. Repeating seed 1's passing order
on the same worker also exposed the leak. With transactional tests restored, the
failing order passed twice. [Isolation trial and replay order](isolation/README.md)
