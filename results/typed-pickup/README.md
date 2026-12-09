# What can a caller learn from a typed pickup request?

A reservation can have several pickup plans. The desk edits one plan at a time.
It can save a draft or approve the chosen plan. A scheduled pickup approves a
plan with its saved gear. Both callers use the [same orchestrator](../../shared/experiments/pickup/update.rb).
Approval collects the reservation through the existing fulfillment service and
links the chosen plan to the resulting rental.

## The input a caller must supply

The [RBS contract](../../shared/experiments/pickup/sig/pickup.rbs) declares two
commands, `Save` and `Approve`. Each requires an integer reservation ID, an
integer plan ID and an explicit choice about extras. A caller using
`KeepExtras` can approve an existing plan without reconstructing its child
records. A caller using `ReplaceExtras` supplies the complete desired list.
Each entry needs a kind and an integer quantity. An existing entry has an ID.
A new entry has a nil ID in Ruby.

| Desk JSON for extras | Command intent | Database effect on the selected plan |
| --- | --- | --- |
| Key omitted | Keep | Preserve all extras |
| `"extras": []` | Replace with empty list | Remove every extra |
| List with entries | Replace with list | Update entries by scoped ID, create entries without IDs, remove absent entries |
| `"extras": null` | Invalid input | Return HTTP 400 before any edit |

The [controller](../../shared/experiments/pickup/controller.rb) decodes JSON
before constructing a command. The [automated caller](../../shared/experiments/pickup/workflow.rb)
constructs its command directly. The lab treats gear as included in the rental
price. A trail plan needs a helmet on approval. A city plan permits an empty
gear list. A draft can omit the helmet. Approval validates the edited state,
and a rejected checkout rolls back the edits.

## What the mutations exposed

Each row changes one line in a temporary copy. Steep checks the controller,
JSON payload decoder and automated caller twice, first against the declared
inputs and then with permissive command and item arguments. The Rails column
describes the outcome of a focused test run against the changed code.

| Change | Typed caller check | Permissive check | Rails behavior test |
| --- | --- | --- | --- |
| Workflow omits the required plan ID | Flagged | Passed | Command construction raised |
| Controller converts a decoded plan ID to a string | Flagged | Passed | Passed. Active Record cast the numeric string during lookup |
| Workflow passes nil as the extras operation | Flagged | Passed | Orchestrator rejected the input |
| Workflow sends a raw hash to the orchestrator | Flagged | Passed | Orchestrator could not read the reservation ID |
| Workflow sends an empty replacement instead of keeping extras | Passed | Passed | City pickup succeeded and lost the saved basket |
| Orchestrator looks up a plan globally | Outside target | Outside target | Accepted a plan belonging to a different reservation |
| Orchestrator skips the helmet rule | Outside target | Outside target | Approved a trail pickup after its helmet was removed |
| Orchestrator removes the transaction around edits and approval | Outside target | Outside target | Rejected checkout left an earlier gear update in place |
| Decoder converts an extra's checked quantity back to a string | Flagged | Passed | Updating the extra raised when checking its quantity |

The baseline passed 11 Rails tests with 51 assertions. The mutation runner checked the expected diagnostic or business failure for each change. [Recorded run](mutations.txt)

The city pickup is the important distinction. The empty replacement satisfies the
input signature and every approval prerequisite. Only the workflow's promise to
preserve saved equipment makes it wrong. A behavior test needs to check the basket
after the successful booking. Testing only the response status would miss the loss.

## Run the trial

With the usual lab bundle installed, run from the repository root:

```sh
bin/lab bin/pickup-trial
bin/ruby-env sh -ec 'cd shared/experiments/http_trials/types && BUNDLE_GEMFILE=$PWD/Gemfile bundle install'
bin/lab bin/pickup-mutations
```

The Rails tests dispatch through an experiment-only HTTP route and invoke the
workflow directly. They create the plan and gear tables inside test transactions
in service database slot 81. Minitest checks post-edit state, ownership of plan
and gear IDs, rollback after a later rejection, duplicate collection, and the
created charge and payment. Steep checks how the two callers build inputs.
The trial supplies small signatures for the Rails and JSON methods used there.
The orchestrator's Active Record implementation runs in the database tests.
The transaction holds the reservation lock through fulfillment, including its
insurer call for an insured location. The trial did not measure lock contention.
