class CheckoutApiTest < ActionDispatch::IntegrationTest
  setup do
    @rider = Rider.create!(name: "Zoe")
    @bike = Bike.create!(code: "P-9", daily_cents: 1800)
    @params = { rider_id: @rider.id, bike_id: @bike.id, days: 1 }
  end

  {
    999 => [999, 1998, 2997, 3996, 4995, 5994, 6993, 7992, 8991, 9990, 10989, 11988, 12987, 13986],
    1800 => [1800, 3600, 5400, 7200, 9000, 10800, 12600, 14400, 16200, 18000, 19800, 21600, 23400, 25200],
    3250 => [3250, 6500, 9750, 13000, 16250, 19500, 22750, 26000, 29250, 32500, 35750, 39000, 42250, 45500]
  }.each do |rate, totals|
    totals.each.with_index(1) do |total, days|
      test "checkout at #{rate} cents for #{days} days" do
        @bike.update!(daily_cents: rate)
        post "/rentals", params: @params.merge(days:, amount_cents: 1), as: :json
        assert_response :created
        receipt = response.parsed_body
        assert_equal total, receipt.fetch("amount_cents")
        assert_equal days, receipt.fetch("days")
        assert_equal total, Rental.find(receipt.fetch("id")).charge.amount_cents
        refute @bike.available?
      end
    end
  end

  [:bike_id, :rider_id, :days].each do |field|
    [nil, "", [], { "id" => 1 }].each do |bad|
      test "checkout rejects #{field} set to #{bad.inspect}" do
        assert_no_difference ["Rental.count", "Charge.count"] do
          post "/rentals", params: @params.merge(field => bad), as: :json
          assert_response :bad_request
        end
      end
    end
  end

  [:bike_id, :rider_id].each do |field|
    test "checkout cannot find #{field}" do
      post "/rentals", params: @params.merge(field => -1), as: :json
      assert_response :not_found
      assert @bike.available?
    end
  end

  [-1, 0, 15, 1.5, "1", "weekend", true].each do |days|
    test "checkout rejects a duration of #{days.inspect}" do
      post "/rentals", params: @params.merge(days:), as: :json
      assert_response 422
      assert_equal "invalid_days", response.parsed_body["error"]
      assert @bike.available?
    end
  end

  test "cannot read an unknown rental" do
    get "/rentals/-1"
    assert_response :not_found
  end

  test "cannot return an unknown rental" do
    post "/rentals/-1/close"
    assert_response :not_found
  end
end
