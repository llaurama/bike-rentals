require_relative "../../../service/test/test_helper"
require "json_schemer"

class InsuranceContractTest < ActiveSupport::TestCase
  class InvalidApproval < StandardError; end

  class CheckedClient < InsuranceClient
    def self.reference(bike)
      response = approved_response(bike)
      return unless response

      body = JSON.parse(response.body)
      raise InvalidApproval unless valid?(body)

      body.fetch("reference")
    end
  end

  class RubyClient < CheckedClient
    def self.valid?(body)
      return false unless body.is_a?(Hash) && body["reference"].is_a?(String) && body.key?("deductible_cents")

      deductible = body.fetch("deductible_cents")

      body.fetch("reference").match?(/\S/) &&
        (deductible.nil? || (deductible.is_a?(Numeric) && deductible >= 0 && deductible == deductible.to_i))
    end
  end

  class SchemaClient < CheckedClient
    spec = YAML.safe_load_file(File.join(__dir__, "openapi.yml"))
    approval = spec.fetch("paths").fetch("/coverage/{code}").fetch("get").fetch("responses").fetch("200")
    SCHEMA = JSONSchemer.schema(approval.fetch("content").fetch("application/json").fetch("schema"))

    def self.valid?(body) = SCHEMA.valid?(body)
  end

  examples = {
    "positive" => [{ deductible_cents: 5000 }, true],
    "zero" => [{ deductible_cents: 0 }, true],
    "unknown" => [{ deductible_cents: nil }, true],
    "missing" => [{}, false],
    "wrong type" => [{ deductible_cents: "0" }, false],
    "negative" => [{ deductible_cents: -1 }, false]
  }
  [InsuranceClient, RubyClient, SchemaClient].each do |client|
    examples.each do |label, (fields, valid)|
      test "#{client.name} with #{label} deductible" do
        bike = Bike.create!(location: Location.create!(name: "Mill", insurance_required: true),
                            code: "CT-8", daily_cents: 1800)
        reservation = Reserve.call(bike:, rider: Rider.create!(name: "Jo"), days: 2).value
        request = stub_request(:get, "https://insurance.example.test/coverage/CT-8").to_return(
          headers: { "Content-Type" => "application/json" }, body: { reference: "POL-8" }.merge(fields).to_json
        )
        checkout = -> { FulfillReservation.call(reservation:, insurance_client: client) }
        if valid || client == InsuranceClient
          rental = checkout.call.value.reload
          assert_equal reservation, rental.reservation
          assert_equal "POL-8", rental.policy.reference
          assert_equal 3600, rental.charge.amount_cents
          assert_equal "authorized", rental.payment.status
        else
          assert_no_difference %w[Rental.count Policy.count Charge.count Payment.count] do
            assert_raises(InvalidApproval, &checkout)
          end
          assert bike.available?
        end
        assert_requested request, times: 1
      end
    end
  end
end
