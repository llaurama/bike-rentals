# Reproduce a test that fails only after another file runs

Both files passed alone. With seed 2, the writer ran first, left a rider in the
database, and broke the reader. Seed 1 passed in the opposite order. Repeating
that passing order in the same worker exposed the leak on the second read.

| Run | File order in each worker | Observed result |
| --- | --- | --- |
| Alone | One fresh worker per file | Both passed |
| Shuffled, seed 1 | Read, write | Passed |
| Shuffled, seeds 2, 3, 4 | Write, read | Reader failed |
| Repeat on one worker | Read, write, read, write | Second read failed |
| Two parallel workers | One file per worker, separate schemas | Both passed |
| Restore transactional tests | Write, read, write, read | All four passed |

Run `bin/lab bin/isolation`. The [runner](../../shared/experiments/isolation/run.rb)
disables Rails transactional tests for the writer and keeps the reader's normal
transaction. It executes each real test through Minitest, records the file
order, and checks that the reader failed on the expected rider. It then restores
the writer's transaction and repeats the failing order twice. Each worker drops
its temporary schema when done. The seeds control file shuffle in this runner.

For this leak, a failed CI run needs to report which files shared the worker,
in what order, and whether they reused the database. Running the failed file
alone would give a green result. [Recorded runs](runs.jsonl)
