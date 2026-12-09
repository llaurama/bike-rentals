# Schedule an uneven Rails suite

Run `bin/lab bin/schedule-scale` to reproduce the [worker measurements](runs.jsonl).
The runner uses Minitest, the app's receipt presenter, PostgreSQL and Redis.
It forks from a warm Rails process. Each worker loads 400 fixture rows for 100
distinct rentals into its own schema. Four out of five tests read preloaded
associations. Every fifth test fetches its rental and associations again with
the Rails query cache disabled. Each test checks the rider and receipt amount.

The [runner](../../shared/experiments/suite_scale/run.rb) distributes 5,000
and 20,000 tests across 24 files. Every fourth file has five times the weight
of a short file. This deliberately gives a round-robin split a bad case.
One serial calibration supplies the file durations for the timing-based split.
The queue hands the next whole file to the first free worker. Each run verifies
that workers completed every file once and executed the expected number of tests.

Each parallel configuration ran three times. Mode order rotated each round,
and worker-count order alternated. Elapsed time runs from queue preparation to
the last worker finishing. The finish gap measures time between the first and
last workers finishing. Fixture time includes preloading associations. Initial
Rails boot, schema creation, calibration, and process teardown fall outside
the parallel timings. Other suites can have different file sizes, database
traffic, and CI startup costs.

## Measured times

Medians in seconds across the three runs. Fixture time uses the slowest worker in each run.

| Tests | Workers | Assignment | Elapsed | Finish gap | Fixture load |
| ---: | ---: | --- | ---: | ---: | ---: |
| 5,000 | 2 | queue | 1.07 | 0.04 | 0.27 |
| 5,000 | 2 | static | 1.41 | 0.77 | 0.27 |
| 5,000 | 2 | timing | 1.05 | 0.06 | 0.26 |
| 5,000 | 4 | queue | 0.78 | 0.09 | 0.35 |
| 5,000 | 4 | static | 1.15 | 0.63 | 0.36 |
| 5,000 | 4 | timing | 0.82 | 0.15 | 0.37 |
| 20,000 | 2 | queue | 3.17 | 0.05 | 0.25 |
| 20,000 | 2 | static | 4.44 | 2.83 | 0.25 |
| 20,000 | 2 | timing | 3.15 | 0.06 | 0.24 |
| 20,000 | 4 | queue | 1.97 | 0.33 | 0.32 |
| 20,000 | 4 | static | 3.71 | 2.71 | 0.32 |
| 20,000 | 4 | timing | 1.89 | 0.14 | 0.33 |

At 20,000 tests on four workers, the static assignment put 12,500 tests on
one worker and 2,500 on each of the others. Both timing-based assignment and
the queue cut the median finish gap below 0.4 seconds. Their elapsed times
differed by 0.08 seconds. These three local rounds do not establish a general
winner between those two strategies.
