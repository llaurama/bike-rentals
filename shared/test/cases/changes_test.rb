class ChangesTest < ActiveSupport::TestCase
  include SetupRental
  fixtures :all

  setup { @rental = open_rental }

  [900, 1800, 2155].product((1..12).to_a).each do |rate, extra|
    test "extend by #{extra} days at #{rate} cents without repricing initial days" do
      @rental.bike.update!(daily_cents: rate)
      assert ExtendRental.call(rental: @rental, days: extra).success?
      assert_equal 2 + extra, @rental.reload.total_days
      assert_equal rate * extra, @rental.outstanding_fees_cents
      assert_equal 3600, @rental.charge.amount_cents
      assert_equal 1, @rental.rental_events.where(kind: "extension").count
    end
  end

  (1..12).each do |first|
    test "prior extension of #{first} days counts toward the two week limit" do
      assert ExtendRental.call(rental: @rental, days: first).success?
      assert_equal :invalid_days, ExtendRental.call(rental: @rental, days: 13 - first).code
      assert_equal [first], @rental.extensions.pluck(:days)
      assert_equal first * 1800, @rental.outstanding_fees_cents
    end
  end

  [-1, 0, 13, 14, 1.5, nil, "2", false].each do |days|
    test "cannot extend by #{days.inspect} days" do
      assert_no_difference ["Extension.count", "RentalEvent.count"] do
        assert_equal :invalid_days, ExtendRental.call(rental: @rental, days:).code
      end
    end
  end

  [1000, 1800, 2500].each do |rate|
    test "same location replacement at #{rate} cents leaves prior charge intact" do
      previous = @rental.bike
      bike = Bike.create!(code: "X", daily_cents: rate, location: previous.location)
      assert ExchangeBike.call(rental: @rental, bike:).success?
      assert previous.available?
      refute bike.available?
      assert_equal bike, @rental.reload.bike
      assert_equal 3600, @rental.charge.amount_cents
      exchange = @rental.exchanges.sole
      assert_equal [previous, bike], [exchange.previous_bike, exchange.replacement_bike]
    end
  end

  test "exchange rejects a different branch" do
    bike = Bike.create!(code: "X", daily_cents: 1800, location: Location.create!(name: "Uptown"))
    assert_equal :wrong_location, ExchangeBike.call(rental: @rental, bike:).code
    assert_empty @rental.exchanges
    assert bike.available?
  end

  test "exchange rejects another rider's bike" do
    bike = Bike.create!(code: "X", daily_cents: 1800, location: @rental.bike.location)
    rider = Rider.create!(name: "Xavier")
    assert Checkout.call(bike:, rider:, days: 1).success?
    assert_equal :unavailable, ExchangeBike.call(rental: @rental, bike:).code
    assert_empty @rental.exchanges
  end

  test "return closes exchanges and extensions" do
    stale = Rental.find(@rental.id)
    assert ReturnBike.call(rental: @rental).success?
    assert_equal :already_returned, ExchangeBike.call(rental: stale, bike: @rental.bike).code
    assert_equal :already_returned, ExtendRental.call(rental: stale, days: 1).code
  end
end
