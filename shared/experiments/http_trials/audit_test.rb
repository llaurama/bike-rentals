require_relative "../insurance/contract_test"
require_relative "../../test/cases/insurance_recording_test"
require_relative "contract"

contract = CoverageContract.new
observed = Hash.new(0)
WebMock.after_request do |request, response|
  next unless request.uri.host == "insurance.example.test"
  args = [request.method.to_s, request.uri.path, response.status.first,
          response.headers&.fetch("Content-Type", nil), response.body]
  errors = contract.inspect_exchange(*args)
  body = JSON.parse(response.body)
  value = body["deductible_cents"]
  kind = if response.status.first == 403
    "denied"
  elsif !body.key?("deductible_cents")
    "missing"
  elsif value.nil?
    "null"
  elsif value == 0
    "zero"
  elsif value.is_a?(Integer) && value.positive?
    "positive"
  else
    "invalid value"
  end
  source = VCR.current_cassette ? "VCR" : "stub"
  observed[[source, args[1], kind, errors]] += 1
end

Minitest.after_run do
  observed.sort.each { |fields, count| puts JSON.generate([*fields, count]) }
  recipe_failure = observed.any? { |(source, path, _, errors), _| source == "stub" && path == "/coverage/T-7" && errors.any? }
  raise "Current setup stub violates the contract" if ENV["STRICT_RECIPE"] == "1" && recipe_failure
  raise "Expected all checkout and cassette requests" unless observed.values.sum == 23
end

class CoverageContractRoutesTest < ActiveSupport::TestCase
  include SetupRental

  test "audit observes the existing service setup stub through checkout" do
    assert_equal "POL-7", open_rental.policy.reference
  end

  test "the same recipe approval with a JSON type and nullable deductible passes" do
    reply = { "reference" => "POL-7", "deductible_cents" => nil }.to_json
    path = "/coverage/T-7"
    request = stub_request(:get, "https://insurance.example.test#{path}").to_return(
      headers: { "Content-Type" => "application/json" }, body: reply
    )
    assert_equal "POL-7", InsuranceClient.reference(Bike.new(code: "T-7"))
    assert_requested request, times: 1
    assert_empty CoverageContract.new.inspect_exchange("get", path, 200, "application/json", reply)
  end

  test "rejects wrong request method, path, response status and media type independently" do
    contract = CoverageContract.new
    exchange = ["get", "/coverage/T-7", 200, "application/json", '{"reference":"R7","deductible_cents":0}']
    assert_empty contract.inspect_exchange(*exchange)
    { 0 => "post", 1 => "/coverage/", 2 => 201, 3 => "text/html" }.each do |i, bad|
      changed = exchange.dup
      changed[i] = bad
      assert_not_empty contract.inspect_exchange(*changed)
    end
  end
end
