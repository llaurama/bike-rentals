# Mixed setup and gradual migration

The [sixth Rails app](../../hybrid) shares the five existing apps' services,
schema and domain tests. Four additional consumer groups measure the choice of
setup for each job. All six strategies execute the same assertions.

| Test group | One uniform setup per app | Mixed setup |
| --- | --- | --- |
| Receipt | Use the app's weekend rental and read its receipt | Read the saved generated weekend rental |
| Duration validation | Obtain the bike and rider from that rental | Pass two unsaved objects to checkout with a zero-day duration |
| Fleet report | Use the rental's bike and create three more bikes individually | Insert four bike rows in one call and sum the same rates |
| Rental workflow | Start from the app's weekend rental, check the charge and return the bike late | Reserve and fulfill a fresh insured booking before checking the charge and returning the bike |

The fixture apps load their fixture inventory for this class. A mixed suite
still pays that initial load. Rows from different tests roll back after each
case. The experiment found an actual setup failure when the fresh workflow
tried to create a second Harbor location. PostgreSQL rejected the duplicate
name. Giving that shop its own name fixed the workflow.

## Reproduce

Use the project's Docker bundle and a disposable Compose project. Run from
the repository root.

```sh
export COMPOSE_PROJECT_NAME=bikes-migration-trials
flock /tmp/bike-trials-timing.lock bin/lab bin/migration-trials timing
bin/lab bin/migration-trials changes
bin/lab sh -ec 'cd hybrid && LAB_SLOT=78 bin/rails test --seed 42'
```

The timing run prepares each database and warms each strategy with one pass.
It starts a fresh Rails process for each sample and executes 15 copies of the
four cases. Three rounds rotate the order by two positions. Wall time includes
boot and fixture loading. Minitest reports suite time separately. The fixed
seed is 42. This short, evenly weighted workload gives each group an equal
share. Existing domain tests already use cheap setup in some places.

The changes run copies the application source to a temporary directory. It
runs the same four cases after every change. The program checks the exact
failing group names, total test count, and counts of failures, errors and skips.

## Four migration steps

| Group moved | Setup retired for that group | Setup files with changed contents | One-cent checkout regression |
| --- | --- | ---: | --- |
| Starting legacy suite | None | 0 | All four groups passed |
| Validation | Loading a saved rental and creating its charge to reject an invalid duration | 1 | All four passed |
| Report | Creating one charge and inserting three individual comparison bikes | 1 | All four passed |
| Workflow | Reusing an already-issued weekend rental to test the checkout amount | 1 | Workflow failed |
| Receipt | Creating a charge inline and maintaining six old fixture files | 14 | Workflow failed |

Each step ran all four groups together before and during the injected regression.
The first three steps each wired one prepared setup method into the test suite.
The final step switched six old fixture files to the shared twelve-file generated
inventory. Fourteen counts twelve fixture paths and two helper files. It does
not mean a developer hand-edited fourteen files. The trial measures files and
behavior. It cannot estimate a team's hours from these edits.

## Two business changes

A $2 booking charge changed the expected total from 3600 to 3800 cents. Before
repair, the hybrid workflow got the new total and the saved receipt got the old
total. Changing the late-fee rule to bill 30 days for a 31-day delay exercised
live return code in every group that checked the fee.

| Setup | Tests that caught a one-cent price regression | Tests stale after the $2 change | Setup repair for the $2 change |
| --- | --- | --- | --- |
| Legacy | None | Receipt and workflow | Edit the inline charge |
| Manual | None | Receipt and workflow | Edit four YAML files |
| Direct | None | Receipt and workflow | Change four amounts in one Ruby helper |
| Service | Receipt and workflow | None | None |
| Generated | None | Receipt and workflow | Regenerate four YAML files |
| Hybrid | Workflow | Receipt | Share the same four regenerated files |

All strategies used the new expectations for both rule changes. The repair
column counts additional setup changes. The legacy repair only restores what
these consumers read. That strategy's known missing records remain documented
in the original comparison. Running the existing full domain suite also tests
real workflows in each app. The regression results here apply to the four
consumer groups.

## Timings for 60 tests

| Strategy | Median suite seconds | Median wall seconds | Wall range, seconds |
| --- | ---: | ---: | ---: |
| legacy | 0.520 | 2.087 | 2.079–2.094 |
| manual | 0.547 | 2.115 | 2.109–2.132 |
| direct | 0.903 | 2.478 | 2.460–2.503 |
| service | 1.199 | 2.768 | 2.761–2.777 |
| generated | 0.540 | 2.105 | 2.090–2.134 |
| hybrid | 0.698 | 2.270 | 2.260–2.318 |

Measured with the trial implementation at `2ff2dfb` on the lab based on
`2b93aa1`. See the [timed samples](timing.jsonl) and [change and migration
runs](changes.jsonl). Each row records one Rails process.
