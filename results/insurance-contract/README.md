# Can the insurance contract catch an incomplete approval?

The current client booked a rental for all six insurer responses. A hand-written
Ruby check and a validator reading the [OpenAPI YAML](../../shared/experiments/insurance/openapi.yml)
agreed on all six. The schema requires the insurer to send `deductible_cents`
on approval. It accepts a nonnegative integer or JSON null.

| Deductible in the HTTP 200 body | Current client | Explicit Ruby check | OpenAPI response schema |
| --- | --- | --- | --- |
| 5000 cents | Booked | Booked | Booked |
| 0 cents | Booked | Booked | Booked |
| null | Booked | Booked | Booked |
| Field missing | Booked | Rejected | Rejected |
| String "0" | Booked | Rejected | Rejected |
| −1 cent | Booked | Rejected | Rejected |

For this trial, an unknown deductible still permits checkout. Each successful
booking issued a rental with policy POL-8, charged 3600 cents and authorized
payment. Checkout stores the policy reference. Zero and null therefore have
the same observable booking outcome. For a malformed approval the two stricter
clients raised an invalid-payload error. The bike stayed available and the counts
of rentals, policies, charges and payments stayed the same.

## Reproduce

After installing the project's bundle, run from the project root:

```sh
bin/lab sh -ec 'cd service && export LAB_SLOT=62 RAILS_ENV=test && bin/rails db:prepare && bin/rails test ../shared/experiments/insurance/contract_test.rb --seed 42'
```

The [18 cases](../../shared/experiments/insurance/contract_test.rb) send the same
WebMock responses through the Rails checkout and read the result from PostgreSQL.
Each case asserts that checkout called the insurer once. The YAML variant uses
json_schemer to validate the parsed body against the declared HTTP 200 JSON
response schema. The experiment covers consumer behavior with synthetic responses.
Provider conformance, route matching and recorded interactions are separate backlog items.
