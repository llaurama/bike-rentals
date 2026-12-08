class RentalsTest < ActionDispatch::IntegrationTest
  include SetupRental
  fixtures :all

  setup do
    @rental = open_rental.reload
  end

  test "one outstanding rental holds the bike and has exactly one two-day charge" do
    assert_nil @rental.returned_at
    assert_equal ["T-7", 1800, "Jo", 2], [@rental.bike.code, @rental.bike.daily_cents, @rental.rider.name, @rental.days]
    assert_equal [3600], Charge.where(rental: @rental).pluck(:amount_cents)
    refute @rental.bike.available?
  end

  test "receipt shows the persisted charge even after the shop changes the rate" do
    @rental.bike.update!(daily_cents: 2200)
    get "/rentals/#{@rental.id}"
    assert_response :ok
    assert_equal({ "bike" => "T-7", "rider" => "Jo", "amount_cents" => 3600,
                   "days" => 2, "returned_at" => nil, "id" => @rental.id }, response.parsed_body)
  end

  test "a second rider cannot check out the same bike" do
    another = Rider.create!(name: "Sol")
    assert_no_difference ["Rental.count", "Charge.count"] do
      post "/rentals", params: { bike_id: @rental.bike_id, rider_id: another.id, days: 1 }, as: :json
      assert_response :conflict
      assert_equal "unavailable", response.parsed_body["error"]
    end
  end

  test "return releases the bike and allows a new rental at today's price" do
    post "/rentals/#{@rental.id}/close"
    assert_response :ok
    assert @rental.reload.bike.available?
    @rental.bike.update!(daily_cents: 2100)
    post "/rentals", params: { bike_id: @rental.bike_id, rider_id: @rental.rider_id, days: 3 }, as: :json
    assert_response :created
    assert_equal 6300, response.parsed_body["amount_cents"]
    assert_equal 3600, @rental.charge.amount_cents
  end

  test "a stale return cannot change the recorded time" do
    stale = Rental.find(@rental.id)
    assert ReturnBike.call(rental: @rental).success?
    first = @rental.returned_at
    assert_not_nil first
    travel 1.hour do
      assert_equal :already_returned, ReturnBike.call(rental: stale).code
      assert_equal first, stale.reload.returned_at
    end
  end

  test "checkout rejects invalid durations" do
    bike = Bike.create!(code: "S-4", daily_cents: 1000)
    [0, 15, 1.5, "2"].each do |days|
      assert_equal :invalid_days, Checkout.call(bike:, rider: @rental.rider, days:).code
    end
    assert bike.available?
  end

  test "a failed charge rolls back checkout and preserves the original error" do
    bike = Bike.create!(code: "S-4", daily_cents: 1000)
    Charge.expects(:create!).raises(ActiveRecord::RecordNotUnique)
    assert_raises(ActiveRecord::RecordNotUnique) do
      Checkout.call(bike:, rider: @rental.rider, days: 2)
    end
    assert bike.available?
  end
end
