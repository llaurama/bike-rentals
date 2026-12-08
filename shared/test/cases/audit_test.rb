class AuditTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  test "the setup has exactly the documented business rule gaps" do
    expected = Rails.root.basename.to_s == "legacy" ? %i[quote checkout_event policy payment] : []
    assert_equal expected, RentalRules.violations(open_rental)
  end

  test "setup preserves the caller's insurance stub" do
    url = "https://insurance.example.test/coverage/T-7"
    stub_request(:get, url).to_return(body: '{"reference":"CALLER"}')
    assert_equal "CALLER", InsuranceClient.reference(open_rental.bike)
  end

  def complete_rental(company: nil)
    site = Location.create!(name: "Depot", insurance_required: true)
    bike = Bike.create!(location: site, code: "Depot-8", daily_cents: 2400)
    rider = Rider.create!(name: "Aya", corporate_account: company)
    stub_request(:get, "https://insurance.example.test/coverage/Depot-8").to_return(body: '{"reference":"P8"}')
    reservation = Reserve.call(bike:, rider:, days: 2).value
    FulfillReservation.call(reservation:).value
  end

  test "corporate invoices and personal authorizations are exclusive" do
    company = CorporateAccount.create!(name: "Mill")
    business = complete_rental(company:)
    assert_empty RentalRules.violations(business)
    business.create_payment!(provider: "legacy", status: "authorized", amount_cents: 4800)
    assert_equal [:unexpected_authorization], RentalRules.violations(business)
    personal = open_rental
    personal.create_invoice!(corporate_account: company, status: "open", amount_cents: 3600)
    assert_includes RentalRules.violations(personal), :unexpected_invoice
  end

  %i[quote checkout_event policy payment charge].each do |part|
    test "audit detects a missing #{part} on the intended rental" do
      rental = complete_rental
      assert_empty RentalRules.violations(rental)
      case part
      when :quote then rental.quote&.update!(status: "draft")
      when :checkout_event then RentalEvent.where(rental:).delete_all
      else rental.public_send(part)&.delete
      end
      assert_includes RentalRules.violations(rental), part
    end
  end
end
