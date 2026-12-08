class ChangeProbeTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  test "compare prepared records with fresh checkouts" do
    @change = ENV.fetch("CHANGE")
    shop = Rails.root.basename.to_s
    prepared = begin
      inspect_rental(open_rental)
    rescue KeyError => error
      raise unless @change == "insurer_v2" && error.key == "policy"

      ["stale_stub"]
    end
    live = inspect_rental(checkout("New"))
    corporate = inspect_rental(checkout("Company", corporate: true))

    assert_equal @change == "missing_payment" ? ["payment"] : [], live
    assert_equal @change == "old_corporate" ? ["invoice", "unexpected_authorization"] : [], corporate
    assert_equal expected_setup(shop), prepared
    Rails.root.join("probe.json").write({ shop:, change: @change, prepared:, live:, corporate: }.to_json)
  end

  private

  def checkout(code, corporate: false)
    location = Location.create!(name: code, insurance_required: true)
    bike = Bike.create!(location:, code:, daily_cents: 1800)
    account = CorporateAccount.create!(name: code) if corporate
    rider = Rider.create!(name: code, corporate_account: account)
    response = { reference: "POL-7" }
    response = { policy: response } if @change == "insurer_v2"
    stub_request(:get, "https://insurance.example.test/coverage/#{code}").to_return(body: response.to_json)
    reservation = Reserve.call(bike:, rider:, days: 2).value
    result = FulfillReservation.call(reservation:)
    assert result.success?, result.code.to_s
    result.value
  end

  def inspect_rental(rental)
    issues = RentalRules.violations(rental).map(&:to_s)
    if !rental.rider.corporate_account && @change == "deposit"
      issues << "deposit" unless rental.payment&.amount_cents == 8600
    end
    if @change == "breakdown"
      lines = rental.quote&.quote_lines&.pluck(:kind, :amount_cents)&.to_h
      issues << "breakdown" unless lines == { "base" => 3300, "tax" => 300 }
    end
    issues
  end

  def expected_setup(shop)
    if shop == "service"
      return ["stale_stub"] if @change == "insurer_v2"
      return ["payment"] if @change == "missing_payment"
      return []
    end

    issues = shop == "legacy" ? %w[quote checkout_event policy payment] : []
    issues << "payment" if @change == "deposit" && shop != "legacy"
    issues << @change if %w[deposit breakdown].include?(@change)
    issues
  end
end
