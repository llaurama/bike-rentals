require_relative "test_helper"

class MaintenanceTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  test "Harbor's current terms apply to the named weekend rental" do
    rental = open_rental.reload
    expected = JSON.parse(ENV.fetch("TERMS"))
    actual = {
      "buyer" => rental.rider.name, "bike" => rental.bike.code, "days" => rental.days,
      "charge" => rental.charge.amount_cents, "provider" => rental.payment.provider,
      "lines" => rental.quote.quote_lines.pluck(:kind, :amount_cents).to_h,
      "events" => rental.rental_events.pluck(:kind).sort,
      "policy" => rental.policy&.reference
    }
    assert_equal expected, actual, "Harbor terms mismatch"
    assert_empty RentalRules.violations(rental)
    assert ReturnBike.call(rental:, late_days: 31).success?
    assert_equal Integer(ENV.fetch("BILLED_DAYS")) * 1800, rental.reload.late_fee.amount_cents
  end
end
