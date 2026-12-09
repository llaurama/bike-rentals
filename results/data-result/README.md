# Return a typed result from pickup

A rental desk needs an HTTP status. An automated collection needs the ID of
the plan it collected or a reason it could not collect it. Both use the same
[experiment service](../../shared/experiments/data_result/outcome.rb).
It calls the existing pickup orchestrator and converts its outcome to one of
two Ruby values.

```ruby
Success = Data.define(:value)
Failure = Data.define(:code)
```

The [RBS signature](../../shared/experiments/data_result/sig/outcome.rbs)
gives the success record a generic payload and limits the failure record to
the two reasons this experiment exposes.

```rbs
type refusal = :not_found | :rejected
type result[T] = Success[T] | Failure
def self.call: (Pickup::Save | Pickup::Approve) -> result[Integer]
```

In a `case`, Steep narrows `Success` to a record with an integer plan ID and
`Failure` to a record with a refusal code. The [workflow](../../shared/experiments/data_result/callers.rb)
returns the ID or code. The controller sends 204, 404 or 422. Malformed desk
input still produces 400. Unexpected exceptions such as a malformed insurer
response propagate. For this trial, domain rejections share one code and a
propagated Active Record lookup failure maps to `:not_found`.

## What changed when we broke it?

| Change | Steep | Observed effect |
| --- | --- | --- |
| Success carries a string ID | Rejected the producer's return type | The mutation stopped at the static check |
| Failure carries a misspelled code | Rejected the constructor argument | The mutation stopped at the static check |
| Caller reads `.value` on the union | Reported a missing method on Failure | The mutation stopped at the static check |
| Controller discards the result | Passed | Desk reported success for a rejected edit |
| Producer maps a rejection to the allowed code `:not_found` | Passed | Desk sent 404 where the workflow required 422 |
| Orchestrator returns Failure inside the transaction after deleting gear | Passed at the producer and callers | Desk correctly sent 422. The database test found that the gear was gone |

The last case matters when converting an exception-based Rails service. An
ordinary return value lets the transaction commit. The working producer maps
the rejection to `Failure` after the exception has left the transaction and
Active Record has rolled back the edit.

## Could we keep one Data class?

The [existing ServiceResult](../../shared/app/services/service_result.rb) stores
a value, code and errors together. We tried a pickup-specific signature with
`value: Integer?` and `success?: bool`. After `raise unless result.success?`,
Steep still treated the value as nullable. The boolean signature gives it no
relationship between the predicate and the value. With separate variants, the
class check expresses that relationship directly. Ruby accepts arbitrary
constructor arguments of the right arity at runtime. The payload and error-code
guarantees depend on type-checking the Ruby code that constructs the variants.

## Reproduce

Install the lab bundle as described in the project README. Then run:

```sh
bin/ruby-env sh -ec 'cd shared/experiments/http_trials/types && BUNDLE_GEMFILE=$PWD/Gemfile bundle install'
bin/lab bin/pickup-results
```

The harness uses the pinned Steep bundle, runs the producer and caller checks,
then makes isolated mutations in temporary copies. Five Rails tests drive both
callers through the real orchestrator and PostgreSQL. The type checker uses
a signature for that orchestrator and its persisted plan. Database tests
exercise its implementation. [Recorded run](run.txt)
