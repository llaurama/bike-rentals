# Insurance HTTP trials

We started from `2b93aa1`. We used synthetic data throughout. The trials run
independently of the five app benchmarks.

## Does the contract catch stale HTTP data?

The cassette check read all three saved interactions and matched method, path,
status and, for HTTP 200, JSON media type and body schema against the pinned
OpenAPI file. One approval passed. The 403 matched a documented status whose
body has no schema. The deliberate NEW-7 regression failed because the provider
nested the approval under a new key. That recording belongs in its failure test.

We then observed the actual HTTP calls during 24 Rails tests at seed 42.
The run passed 134 assertions. It exercised all three cassette interactions,
18 WebMock calls from the existing contract trial, one call from the service
setup recipe and one repaired recipe response. The 18 calls contained three each with a positive amount, zero,
null, a missing field, a string, and a negative amount. The assertions in the
contract trial distinguish booking from rejection. The recipe issued its rental
but omitted the JSON media type and the deductible. The strict recipe check
failed at media selection. The same policy reference with an explicit JSON
media type and null deductible passed the client and schema checks. Both the standalone cassette check and the strict
recipe check exited nonzero. Four additional controls rejected the wrong method,
path, status and media type. These counts cover the selected tests.

[Observed calls grouped by source, path, case, errors and count](observed.jsonl)

## What detects a provider change?

Each case made a fresh GET to a loopback insurance server for a known bike.
Before that call, we exercised the existing client with VCR and queried a fixed
Rack fake. Both kept giving the expected baseline response in all seven cases.
For this trial we added a USD currency enum to the in-memory contract. The
document comparison checked for any structural change to the spec, including
the response enum. It does not classify compatibility.

| Provider case | Spec changed | Live HTTP | Expected reference | Pinned status and schema | Consumer's quoted terms |
| --- | --- | --- | --- | --- | --- |
| Original approval | No | 200 | Pass | Pass | Pass |
| Remove required deductible | Yes | 200 | Pass | Fail | Fail |
| Allow and return CAD | Yes | 200 | Pass | Fail | Fail |
| Move operation to v2 | Yes | 404 | Fail | Fail | Fail |
| Change 5000 cents to 7500 | No | 200 | Pass | Pass | Fail |
| Delay 400 ms with a 150 ms client read timeout | No | Timeout | Fail | No response | Fail |
| Return 503 | No | 503 | Fail | Fail | Fail |

The known-bike expectation required reference COVER-536, USD and 5000 cents.
Only that comparison detected the plausible wrong amount. A consumer assertion
of those terms needs a stable test booking agreed with the provider. The live
probe compares the reference from the response with the expected value. It
does not invoke the checkout client on the loopback connection.
The previous checkout trial measured database effects. Each change ran once in
isolation after the baseline, with retries disabled. [Provider observations](provider.jsonl)

## Does a generated signature catch a missing nil guard?

We generated an RBS accessor for the required deductible directly from the
same YAML used at runtime. A tiny Ruby caller rendered an unknown or numeric
amount. Steep 2.1.0 passed the guarded caller. Removing the guard in a temporary
copy produced exactly one diagnostic before execution:

```text
Type `(::Integer | nil)` does not have method `div`
```

This took one isolated development dependency, a four-line Steepfile, a
20-line generator and a hand-written caller signature in the generator.
The caller consumes an object with a typed accessor. Its input signature
makes the field available to Steep. A raw JSON parse still needs runtime
validation. The generator covers this one required integer-or-null field.
If its name or supported types change, generation fails for review.

## Run

From the repo root, with the usual lab bundle installed:

```sh
bin/lab sh -ec 'cd service && export RAILS_ENV=test LAB_SLOT=77 && bin/rails db:prepare && bin/rails test ../shared/experiments/http_trials/audit_test.rb --seed 42'
bin/ruby-env bundle exec ruby shared/experiments/http_trials/provider_trial.rb
bin/ruby-env sh -ec 'cd shared/experiments/http_trials/types && export BUNDLE_GEMFILE=$PWD/Gemfile && bundle install && bundle exec ruby trial.rb'
```

Set `STRICT_RECIPE=1` in the first command's environment inside the container
to reproduce the recipe failure. In CI, use that exit status to block a stale
positive setup response. Run the cassette checker on recordings expected to
describe valid interactions. A mixed cassette like this one needs its
intentional failure cases checked separately or explicitly accounted for. To
reproduce the incompatible recording:

```sh
bin/ruby-env bundle exec ruby shared/experiments/http_trials/contract.rb shared/test/cassettes/coverage.yml
```
