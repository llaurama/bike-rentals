# What it cost to keep a generated rental current

Use generated fixtures for a few shared, expensive checkouts. Keep a live
checkout test alongside each important business path. Before expanding the
catalog, give rows stable identities and decide who clears tables when their
last row disappears.

Across six cumulative releases, generation reduced hand edits from four files
to two. It also produced more lines to review. We counted the changes in the
scripted repairs, not developer minutes or the cost of writing the generator.

| Setup | Files edited by hand | Lines edited by hand | Machine-written YAML | Total lines in the final repairs |
| --- | ---: | ---: | ---: | ---: |
| Manual | 4 | 15 | 0 | 15 |
| Generated | 2 | 4 | 19 in 4 files | 23 |

A replacement counts as one deletion and one insertion. Each file counts once
per release. Both apps received the same business code and consumer assertions.
We excluded those shared edits, including the caller's insurer stub. We counted
the generator's own insurer stub. We recorded the failed deletion attempt
separately to avoid counting the same policy twice.

## What broke

Each release inherited the last repair. Jo still paid $36 for two days.
Checking the receipt alone would have missed changes to tax, routing and events.

| Release | What the old data did | Required maintenance |
| --- | --- | --- |
| Waive one day on a 31-day late return | Both rentals still worked. The fee fell from 31 days to 30. | No fixture changed. |
| Split $36 into $33 base and $3 tax | Both snapshots still showed a $36 base. | Edit the manual line items or regenerate one file. |
| Switch Harbor to the modern payment provider | Both snapshots named the old provider. | Edit the manual payment or regenerate one file. |
| Record price disclosure | Neither snapshot included the new event. | Add a manual event or regenerate one file. |
| Nest the policy reference in the insurer response | Both snapshots still worked. Only regeneration hit the stale stub. | Change the recipe's response. No YAML changed. |
| Retire Harbor's insurance requirement | Both snapshots retained the old policy. The generator refused the obsolete file. | Keep an explicit empty policy fixture. The exporter needed a change to emit it. |

### Deleting the file left the row behind

We removed the obsolete policy file from both apps. Refresh then passed.
Both consumer tests still failed. Rails 8.1.4.1 clears tables named by the
fixture sets it loads. With no policy file, the prior policy stayed in
PostgreSQL. Both apps reused the rental ID and found the old row.

An empty YAML mapping kept the table on Rails' cleanup list. The experiment
changed the temporary exporter to retain that empty table. Both apps then
passed 514 tests each, including the new check. A production generator could
keep a list of the tables it owns. It should never clear unrelated tables.

### Creation order made a large diff

We extended the temporary export with a second, corporate booking and reversed
their creation order. Both passed the business rules. Their bikes, riders,
terms, charges, line items, billing and events matched. PostgreSQL assigned
IDs in creation order. The exporter wrote these IDs and their foreign keys.
That changed 11 of 14 YAML files and 66 lines.

Sorting the same two inputs restored identical bytes. Sorting alone cannot
protect existing numeric IDs when a new booking sorts ahead of them. Use
stable scenario labels for records and associations before scaling up.

### A broken checkout failed safely

We suppressed payment creation in the real checkout service. A write attempt
failed the payment rule and left every snapshot byte intact. This checks a
failure before writing. We did not simulate a crash halfway through a write.

## Reproduce the experiment

Follow the [project setup](../../README.md#run-locally), then run
`bin/lab bin/maintenance`. It prepares two databases in slot 51 and copies
the apps into a temporary folder. Use `bin/lab env LAB_SLOT=52 bin/maintenance`
for a separate slot. Keep the same databases throughout a run so the deletion
probe can detect old rows. The script never edits the checkout's fixtures.

The [plan](plan.md) records the criteria before the run. The [runner](../../bin/maintenance)
uses [release edits](../../shared/maintenance/releases.rb) and an independent
[consumer check](../../shared/maintenance/consumer.rb). It verifies each repair
with a fresh Rails process and repeats generation to catch unstable output.
Only the last release runs both complete suites. The order probe extends the
single-rental generator temporarily. It does not add a second production recipe.

The [raw evidence](run.jsonl) records one JSON object per release or control.
A zero in a consumer count means the named business assertion failed as expected.
One means the focused test passed. The last release reports the full counts.
The edits and export fields retain the exact changed lines.
