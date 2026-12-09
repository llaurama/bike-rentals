# When a nested pickup edit fails

A desk agent requests nine rental days, revised rates, a second helmet and
confirmation. Pricing first updates the one-day rate, deletes the three-day
rate and adds a seven-day rate. Next it checks the nine-day rate and rebuilds
the estimate. Gear can change independently. Confirmation requires pricing to
succeed. These are synthetic rules for this trial.

We submitted the same PATCH under four transaction policies. For each policy
we ran a success control and three failures. After every PATCH we disconnected
Active Record, verified the next PostgreSQL connection had a different backend
PID, and made the GET a frontend would use to reload the reservation.

## What survives the refetch?

Initially the reservation is pending for two days, the estimate is 3600 cents,
and the plan includes one helmet. All four success controls returned 200 and
persisted nine days, the revised rates, a 11700-cent estimate, two helmets and
confirmation.

| Policy | Invalid nine-day rate or crash while updating that rate | Crash rebuilding the estimate after rates succeeded |
| --- | --- | --- |
| Nested transactions join the parent. Services log and return failures. | Earlier rate edits persisted. The nine-day rate kept its old value. | All revised rates persisted. |
| Give only the rate editor a savepoint. Services log and return failures. | All rate edits rolled back. | All revised rates persisted. The rate editor had already finished. |
| Give the entire pricing branch a savepoint. Recover at the parent. | All rate edits rolled back. | All rate edits rolled back, including the successful rate editor's work. |
| Roll back the whole request on pricing failure. | Original reservation, rates and gear survived. | Original reservation, rates and gear survived. |

In the first three policies the parent saved nine days, the gear service saved
two helmets and confirmation stopped. The GET still returned the old 3600-cent
estimate. If the UI presents that estimate as current, partial success needs
another business rule. The parent could invalidate the estimate, or include
the duration edit in the pricing transaction. A refetch faithfully exposes the
mixed state.

A returned Failure is a Ruby value. In the joined case the child rescued after
its transaction block, but it had joined the outer transaction. Its caller
continued, so the outer transaction committed earlier writes. In the partial
policy, the pricing service translates a failed Result to an exception inside
the pricing savepoint, then returns the failure after rollback. The parent can
continue with gear. [Update cascade](../../shared/experiments/cascade/update.rb)

## What reaches the desk and monitoring?

An invalid 600-cent rate returned 422 with field `rates[9].cents` and the
message “Day-9 rate must be between 1000 and 5000 cents.” A simulated
`NoMethodError` returned 500 with a generic message. Each response included
a request ID and the policy's save outcome. The separate GET verified the
database state behind that outcome.

| Propagation | Invalid rate | Unexpected rate exception | Unexpected estimate exception |
| --- | --- | --- | --- |
| Log at each returning service | 3 error logs, 0 exception reports | 3 error logs, 0 exception reports | 2 error logs, 0 exception reports |
| Recover at the parent and explicitly report unexpected faults | 0 error logs, 0 reports | 1 handled report | 1 handled report |
| Let unexpected faults escape to the request observer | 0 error logs, 0 reports | 1 report marked unhandled by the observer | 1 report marked unhandled by the observer |

The same Active Support error reporter wrapped every request with `record`.
In the log-only policies, the reporter saw a normal return even when the
controller rendered HTTP 500. In the partial policy the recovering parent
explicitly reported the original exception. In the atomic policy the observer
reported the exception and re-raised it before the controller rendered the
error. The subscriber checked object identity, original stack origin and request
ID. Log counts include only the experiment's application error logs.
Datadog and Rollbar delivery, log ingestion, and HTTP status metrics depend
on the deployed integrations. [HTTP and reporting code](../../shared/experiments/cascade/http.rb)

## Reproduce

From the repo root with the lab bundle installed, run `bin/lab bin/cascade-trial`.
The runner checks the API response, exact service order, committed state,
error-log layers and exception reports for every case. It uses test database
slot 82 and drops the temporary schema afterward. Each case injects one failure.
[Recorded results for all sixteen requests](run.jsonl)
