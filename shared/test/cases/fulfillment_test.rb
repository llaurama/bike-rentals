class FulfillmentTest < ActiveSupport::TestCase
  setup do
    @location = Location.create!(name: "Mill")
    @bike = Bike.create!(location: @location, code: "M-4", daily_cents: 1799)
    @rider = Rider.create!(name: "Bo")
    @url = "https://insurance.example.test/coverage/M-4"
  end

  def reserve(channel = "online")
    params = channel == "partner" ? { partner: Partner.create!(name: "City Pass"), external_id: "A" } : {}
    Reserve.call(rider: @rider, bike: @bike, channel:, days: 2, **params).value
  end

  %w[online partner walk_in].product([true, false], %w[legacy modern invoice]).each do |channel, insured, billing|
    { 0 => 3598, 1 => 3563, 25 => 2699, 50 => 1799 }.each do |percent, amount|
      test "#{channel} insured #{insured} #{billing} #{percent} percent discount" do
        @location.update!(insurance_required: insured)
        stub_request(:get, @url).to_return(body: '{"reference":"MILL"}') if insured
        @rider.create_membership!(discount_percent: percent) if percent.positive?
        if billing == "invoice"
          @rider.update!(corporate_account: CorporateAccount.create!(name: "West"))
        else
          Flipper.stubs(:enabled?).with(:modern_payments).returns(billing == "modern")
        end

        reservation = reserve(channel)
        rental = FulfillReservation.call(reservation:).value.reload
        assert_equal [reservation, @rider, @bike], [rental.reservation, rental.rider, rental.bike]
        assert_equal amount, rental.charge.amount_cents
        assert_equal amount, rental.quote.total_cents
        assert rental.quote.balanced?
        assert_equal "finalized", rental.quote.status
        assert_equal ["checkout"], rental.rental_events.pluck(:kind)
        if insured
          assert_equal "MILL", rental.policy.reference
          assert_requested :get, @url, times: 1
        else
          assert_nil rental.policy
          assert_not_requested :get, @url
        end
        if billing == "invoice"
          assert_nil rental.payment
          assert_equal [@rider.corporate_account, amount, "open"],
                       [rental.invoice.corporate_account, rental.invoice.amount_cents, rental.invoice.status]
        else
          assert_nil rental.invoice
          assert_equal [billing, amount, "authorized"],
                       [rental.payment.provider, rental.payment.amount_cents, rental.payment.status]
        end
      end
    end
  end

  [nil, "", " ", 123, false].each do |reference|
    test "missing insurance approval #{reference.inspect} leaves no charge" do
      @location.update!(insurance_required: true)
      stub_request(:get, @url).to_return(body: { reference: }.to_json)
      reservation = reserve
      assert_no_difference ["Rental.count", "Charge.count", "Policy.count"] do
        assert_equal :insurance_denied, FulfillReservation.call(reservation:).code
      end
      assert @bike.available?
    end
  end

  test "insurer refuses then approves the same booking" do
    @location.update!(insurance_required: true)
    stub_request(:get, @url).to_return(status: 403).then.to_return(body: '{"reference":"GOOD"}')
    reservation = reserve
    assert_equal :insurance_denied, FulfillReservation.call(reservation:).code
    assert_equal "GOOD", FulfillReservation.call(reservation:).value.policy.reference
  end

  test "pending identity check cannot start a rental" do
    @rider.create_identity_check!(status: "pending")
    assert_equal :not_confirmed, FulfillReservation.call(reservation: reserve).code
    assert @bike.available?
  end

  test "an issued rental cannot be cancelled or issued again" do
    reservation = reserve
    assert FulfillReservation.call(reservation:).success?
    assert_equal :unavailable, FulfillReservation.call(reservation: reservation.reload).code
    assert_equal :already_collected, CancelReservation.call(reservation:).code
    assert_equal 1, @bike.rentals.count
  end

  test "audit write failure rolls back all checkout records" do
    reservation = reserve
    RentalEvent.expects(:create!).raises(ActiveRecord::RecordInvalid)
    assert_no_difference ["Rental.count", "Quote.count", "Charge.count", "Payment.count"] do
      assert_raises(ActiveRecord::RecordInvalid) { FulfillReservation.call(reservation:) }
    end
    assert @bike.available?
  end
end
